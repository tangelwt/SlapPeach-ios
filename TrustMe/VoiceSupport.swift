import AVFoundation
import SwiftUI

@MainActor
final class VoicePlayer: ObservableObject {
    @Published var isPlaying = false
    /// True only after the intro has played to the end.
    /// Starting or pausing playback does not unlock anything.
    @Published var didPlay = false
    private var player: AVPlayer?
    private var currentURL: String?
    private var endObserver: NSObjectProtocol?

    func toggle(urlString: String?) {
        guard let urlString, let url = URL(string: urlString) else { return }
        if isPlaying {
            // Pause mid-intro: not finished, stays locked.
            player?.pause()
            isPlaying = false
            return
        }
        if let player, currentURL == urlString, !didPlay {
            // Resume the same intro where it paused.
            player.play()
            isPlaying = true
            return
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        currentURL = urlString
        didPlay = false
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isPlaying = false
                self?.didPlay = true
            }
        }
        player?.play()
        isPlaying = true
    }

    func stop() {
        player?.pause()
        isPlaying = false
    }
}

@MainActor
final class VoiceRecorder: ObservableObject {
    @Published var isRecording = false
    @Published var seconds: Double = 0
    @Published var fileURL: URL?
    private var recorder: AVAudioRecorder?
    private var timer: Timer?

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker])
        try session.setActive(true)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("intro-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        let next = try AVAudioRecorder(url: url, settings: settings)
        guard next.record(forDuration: 15) else {
            throw APIClientError.message(String(localized: "Recording could not start. Please try again."))
        }
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
        recorder = next
        fileURL = url
        isRecording = true
        seconds = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let current = self.recorder, self.isRecording else { return }
                if current.isRecording {
                    self.seconds = current.currentTime
                } else {
                    if self.seconds >= 14.7 { self.seconds = 15 }
                    self.finish()
                }
            }
        }
    }

    func stop() {
        seconds = max(seconds, recorder?.currentTime ?? 0)
        recorder?.stop()
        finish()
    }

    func discard() {
        if isRecording { stop() }
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
        fileURL = nil
        seconds = 0
    }

    private func finish() {
        timer?.invalidate()
        timer = nil
        isRecording = false
        recorder = nil
    }
}

struct VoiceIntroCard: View {
    let profile: Profile
    var continueTitle: LocalizedStringKey = "Continue"
    var showsContinue = true
    var compact = false
    var onContinue: () -> Void = {}
    @StateObject private var player = VoicePlayer()

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 18) {
            Text("Voice first")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.ink.opacity(0.7))
            if !compact {
                Text("\(profile.displayName), \(max(profile.age, 18))")
                    .font(.largeTitle.bold())
                    .foregroundStyle(Theme.ink)
                Text(profile.city)
                    .foregroundStyle(Theme.ink.opacity(0.7))
            }
            Text(LocalizedStringKey(compact ? "Your short introduction. People hear this before they see your photos." : "Hear a short introduction before photos and the full profile."))
                .font(.subheadline)
                .foregroundStyle(Theme.ink.opacity(0.7))

            if !compact {
                // Voice-first ritual: photo stays behind a light veil
                // until the intro has been heard.
                ZStack {
                    LinearGradient(colors: [Theme.tealLight, Theme.tealMid, Theme.glass],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    EllipticalGradient(colors: [Theme.peachSoft, .clear],
                                       center: UnitPoint(x: 0.99, y: 1), endRadiusFraction: 0.38)
                    Image(systemName: "person.fill")
                        .font(.system(size: 84))
                        .foregroundStyle(.white.opacity(0.85))
                        .blur(radius: player.didPlay || Theme.debugNoBlur ? 0 : 7)
                    VStack(spacing: 6) {
                        Image(systemName: player.didPlay ? "lock.open.fill" : "lock.fill")
                            .font(.title3.bold())
                        Text(LocalizedStringKey(player.didPlay ? "Photo ready to unlock" : "Listen to unlock the photo"))
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.lagoon.opacity(0.63)))
                }
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.white.opacity(0.55), lineWidth: 1.4)
                }
                .animation(.easeInOut(duration: 0.45), value: player.didPlay)
            }

            VoiceWaveform(isPlaying: player.isPlaying)

            Button {
                player.toggle(urlString: profile.voiceUrl)
            } label: {
                HStack {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    Text(LocalizedStringKey(player.isPlaying ? "Pause intro" : "Play intro"))
                    Spacer()
                    Text("\(Int(profile.voiceSeconds ?? 15))s")
                        .foregroundStyle(Theme.ink.opacity(0.7))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .buttonStyle(.jelly)
            .disabled(profile.voiceUrl == nil)
            .accessibilityLabel(player.isPlaying ? "Pause intro for \(profile.displayName), \(Int(profile.voiceSeconds ?? 15))s" : "Play intro for \(profile.displayName), \(Int(profile.voiceSeconds ?? 15))s")

            if showsContinue {
                Button(continueTitle) {
                    player.stop()
                    onContinue()
                }
                .buttonStyle(.jellyPrimary)
                .disabled(!player.didPlay)
                .controlSize(.large)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 28)
        .onDisappear { player.stop() }
    }
}

/// Long voice bar under the square photo card (design mockup style):
/// round play button + waveform + duration.
struct VoiceBar: View {
    @ObservedObject var player: VoicePlayer
    let profile: Profile

    var body: some View {
        Button {
            player.toggle(urlString: profile.voiceUrl)
        } label: {
            HStack(spacing: 12) {
                JellyOrb(icon: player.isPlaying ? "pause.fill" : "play.fill", fill: true, size: 40)
                VoiceWaveform(isPlaying: player.isPlaying, barCount: 28)
                Text(verbatim: "0:\(String(format: "%02d", Int(profile.voiceSeconds ?? 15)))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(GelPressStyle())
        .jellyGlass(cornerRadius: 19, rim: 2.5)
        .disabled(profile.voiceUrl == nil)
        .accessibilityLabel(player.isPlaying ? "Pause intro for \(profile.displayName)" : "Play intro for \(profile.displayName)")
    }
}

/// Discover voice-first card, design-mockup style: square photo card
/// with only a light gaussian blur before the intro is heard (silhouette
/// and mood stay visible, nothing is heavily covered), the long voice
/// bar underneath, and Continue once the intro has played to the end.
/// The backend always sends the original photo; the veil is just a
/// light gaussian layer over it, lifted once the intro is heard.
struct VoiceFirstSquareCard: View {
    let profile: Profile
    var continueTitle: LocalizedStringKey = "Continue"
    var onContinue: () -> Void = {}
    @StateObject private var player = VoicePlayer()

    var body: some View {
        VStack(spacing: 12) {
            squarePhoto
            VoiceBar(player: player, profile: profile)
                .padding(.top, -17)
            Button(continueTitle) {
                player.stop()
                onContinue()
            }
            .buttonStyle(.jellyPrimary)
            .disabled(!player.didPlay)
            .controlSize(.large)
            .frame(maxWidth: .infinity)
        }
        .onDisappear { player.stop() }
    }

    private var squarePhoto: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                ZStack(alignment: .bottomLeading) {
                    photoLayer
                        // Light gaussian only; slight scale hides the
                        // transparent fringe blur leaves at the edges.
                        .blur(radius: player.didPlay || Theme.debugNoBlur ? 0 : 9)
                        .scaleEffect(player.didPlay || Theme.debugNoBlur ? 1 : 1.05)
                    LinearGradient(
                        colors: [.clear, Theme.glassMilk.opacity(0.57), Theme.glassBright.opacity(0.96)],
                        startPoint: UnitPoint(x: 0.5, y: 0.55),
                        endPoint: .bottom
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(profile.displayName), \(max(profile.age, 18))")
                                .font(.title.bold())
                            Spacer()
                            if let miles = profile.distanceMiles {
                                Text("\(miles) mi")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                        Text(profile.city)
                            .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                GlassRim(shape: RoundedRectangle(cornerRadius: 28), width: 3.2)
            }
            .overlay(alignment: .topLeading) {
                HStack(spacing: 5) {
                    Image(systemName: player.didPlay ? "lock.open.fill" : "lock.fill")
                        .font(.caption2.bold())
                    Text(LocalizedStringKey(player.didPlay ? "Photo ready to unlock" : "Listen to unlock the photo"))
                        .font(.caption2.weight(.bold))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .jellyPill(tone: .frosted)
                .padding(.top, 15)
                .padding(.leading, 12)
                .padding(.trailing, 108)
            }
            .animation(.easeInOut(duration: 0.45), value: player.didPlay)
    }

    @ViewBuilder
    private var photoLayer: some View {
        if let photo = profile.photos.first {
            RemotePhoto(url: photo.url)
        } else {
            ZStack {
                LinearGradient(colors: [Theme.tealLight, Theme.tealMid, Theme.glass],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                EllipticalGradient(colors: [Theme.peachSoft, .clear],
                                   center: UnitPoint(x: 0.95, y: 1), endRadiusFraction: 0.42)
                Image(systemName: "person.fill")
                    .font(.system(size: 150))
                    .foregroundStyle(.white.opacity(0.8))
                    .offset(y: 36)
            }
        }
    }
}
