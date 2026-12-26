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
final class VoiceRecorder: NSObject, ObservableObject, AVAudioRecorderDelegate {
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
        recorder = try AVAudioRecorder(url: url, settings: settings)
        recorder?.delegate = self
        recorder?.record(forDuration: 15)
        fileURL = url
        isRecording = true
        seconds = 0
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.seconds = self.recorder?.currentTime ?? self.seconds
                if self.recorder?.isRecording != true {
                    self.finish()
                }
            }
        }
    }

    func stop() {
        recorder?.stop()
        finish()
    }

    private func finish() {
        timer?.invalidate()
        timer = nil
        isRecording = false
        seconds = recorder?.currentTime ?? seconds
    }
}

struct VoiceIntroCard: View {
    let profile: Profile
    var continueTitle = "Continue"
    var showsContinue = true
    var compact = false
    var onContinue: () -> Void = {}
    @StateObject private var player = VoicePlayer()

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 18) {
            Text("Voice first")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if !compact {
                Text("\(profile.displayName), \(profile.age)")
                    .font(.largeTitle.bold())
                Text(profile.city)
                    .foregroundStyle(.secondary)
            }
            Text(LocalizedStringKey(compact ? "Your short introduction. People hear this before they see your photos." : "Hear a short introduction before photos and the full profile."))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if !compact {
                // Voice-first ritual: photo stays a blurred silhouette
                // until the intro has been heard.
                ZStack {
                    Color(.tertiarySystemFill)
                    Image(systemName: "person.fill")
                        .font(.system(size: 84))
                        .foregroundStyle(Theme.accent.opacity(0.7))
                        .blur(radius: player.didPlay ? 0 : 7)
                    VStack(spacing: 6) {
                        Image(systemName: player.didPlay ? "lock.open.fill" : "lock.fill")
                            .font(.title3.bold())
                        Text(LocalizedStringKey(player.didPlay ? "Photo ready to unlock" : "Listen to unlock the photo"))
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(.black.opacity(0.28)))
                }
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .animation(.easeInOut(duration: 0.45), value: player.didPlay)
            }

            Button {
                player.toggle(urlString: profile.voiceUrl)
            } label: {
                HStack {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    Text(LocalizedStringKey(player.isPlaying ? "Pause intro" : "Play intro"))
                    Spacer()
                    Text("\(Int(profile.voiceSeconds ?? 15))s")
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .buttonStyle(.glass)
            .disabled(profile.voiceUrl == nil)
            .accessibilityLabel(player.isPlaying ? "Pause intro for \(profile.displayName), \(Int(profile.voiceSeconds ?? 15))s" : "Play intro for \(profile.displayName), \(Int(profile.voiceSeconds ?? 15))s")

            if showsContinue {
                Button(continueTitle) {
                    player.stop()
                    onContinue()
                }
                .buttonStyle(.glassProminent)
                .disabled(!player.didPlay)
                .controlSize(.large)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .onDisappear { player.stop() }
    }
}

/// Simple waveform for the long voice bar under the square card.
struct VoiceWaveform: View {
    var isPlaying = false
    private let heights: [CGFloat] = [8, 14, 20, 12, 24, 16, 28, 18, 10, 22, 26, 14, 20, 12, 24, 16, 9, 18, 13, 21]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(heights.indices, id: \.self) { index in
                Capsule()
                    .fill(Theme.accent.opacity(isPlaying ? 0.95 : 0.55))
                    .frame(width: 3, height: heights[index])
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 30)
        .animation(.easeInOut(duration: 0.25), value: isPlaying)
        .accessibilityHidden(true)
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
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.accent))
                VoiceWaveform(isPlaying: player.isPlaying)
                Text(verbatim: "0:\(String(format: "%02d", Int(profile.voiceSeconds ?? 15)))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .disabled(profile.voiceUrl == nil)
        .accessibilityLabel(player.isPlaying ? "Pause intro for \(profile.displayName)" : "Play intro for \(profile.displayName)")
    }
}

/// Discover voice-first card, design-mockup style: square photo card
/// with only a light gaussian blur before the intro is heard (silhouette
/// and mood stay visible, nothing is heavily covered), the long voice
/// bar underneath, and Continue once the intro has played to the end.
/// While locked the backend sends only a server-preblurred preview
/// (blurredPhotoUrl), never the original photo URL.
struct VoiceFirstSquareCard: View {
    let profile: Profile
    var continueTitle = "Continue"
    var onContinue: () -> Void = {}
    @StateObject private var player = VoicePlayer()

    var body: some View {
        VStack(spacing: 12) {
            squarePhoto
            VoiceBar(player: player, profile: profile)
            Button(LocalizedStringKey(continueTitle)) {
                player.stop()
                onContinue()
            }
            .buttonStyle(.glassProminent)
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
                        .blur(radius: player.didPlay ? 0 : (profile.blurredPhotoUrl == nil ? 9 : 2))
                        .scaleEffect(player.didPlay ? 1 : 1.05)
                    LinearGradient(colors: [.clear, .black.opacity(0.45)],
                                   startPoint: UnitPoint(x: 0.5, y: 0.55),
                                   endPoint: .bottom)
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
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    .padding(16)
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(alignment: .topLeading) {
                HStack(spacing: 5) {
                    Image(systemName: player.didPlay ? "lock.open.fill" : "lock.fill")
                        .font(.caption2.bold())
                    Text(LocalizedStringKey(player.didPlay ? "Photo ready to unlock" : "Listen to unlock the photo"))
                        .font(.caption2.weight(.bold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .glassEffect(.regular, in: .capsule)
                .padding(12)
            }
            .animation(.easeInOut(duration: 0.45), value: player.didPlay)
    }

    @ViewBuilder
    private var photoLayer: some View {
        if !player.didPlay, let blurredPhotoUrl = profile.blurredPhotoUrl {
            RemotePhoto(url: blurredPhotoUrl)
        } else if let photo = profile.photos.first {
            RemotePhoto(url: photo.url)
        } else {
            ZStack {
                Color(.tertiarySystemFill)
                Image(systemName: "person.fill")
                    .font(.system(size: 150))
                    .foregroundStyle(Theme.accent.opacity(0.65))
                    .offset(y: 36)
            }
        }
    }
}
