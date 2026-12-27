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
        let asset = AVURLAsset(url: url, options: [
            "AVURLAssetHTTPHeaderFieldsKey": APIClient.shared.mediaHeaders(),
        ])
        let item = AVPlayerItem(asset: asset)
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

/// Both the caption and the player use the same overlap at the photo edge.
struct VoiceBar: View {
    static let overlap: CGFloat = 13
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ObservedObject var player: VoicePlayer
    let profile: Profile

    var body: some View {
        Button {
            player.toggle(urlString: profile.voiceUrl)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(x: player.isPlaying ? 0 : 1)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(LinearGradient(
                        colors: [Theme.apricot, Theme.peach, Theme.cherry],
                        startPoint: .topTrailing, endPoint: .bottomLeading)))
                    .shadow(color: Theme.peachDeep.opacity(0.17), radius: 3, y: 1)
                VoiceWaveform(isPlaying: player.isPlaying, barCount: 34)
                Text(verbatim: "0:\(String(format: "%02d", Int(profile.voiceSeconds ?? 15)))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                    .fixedSize()
                Image(systemName: "waveform")
                    .font(.subheadline.bold())
                    .foregroundStyle(Theme.tealDeep)
                    .accessibilityHidden(true)
            }
            .padding(.leading, 9)
            .padding(.trailing, 13)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background { milkGlass }
            .contentShape(Rectangle())
        }
        .buttonStyle(GelPressStyle())
        .disabled(profile.voiceUrl == nil)
        .accessibilityLabel(player.isPlaying ? "Pause intro for \(profile.displayName)" : "Play intro for \(profile.displayName)")
    }

    private var milkGlass: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return ZStack {
            if reduceTransparency {
                shape.fill(Color(hex: 0xEEF6F3))
            } else {
                shape.fill(.thinMaterial).environment(\.colorScheme, .light)
                shape.fill(LinearGradient(
                    colors: [.white.opacity(0.78), Color(hex: 0xFCF7F0).opacity(0.58), .white.opacity(0.45)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            shape.strokeBorder(.white.opacity(0.82), lineWidth: 1)
        }
        .shadow(color: Theme.tealDeep.opacity(0.09), radius: 4, y: 2)
        .allowsHitTesting(false)
    }
}

/// Slap away is immediately available. An early kiss can start playback,
/// but only a finished listen unlocks the profile.
struct VoiceFirstSquareCard<Banner: View>: View {
    let profile: Profile
    let onLikeAttempt: () -> Void
    let onPass: () -> Void
    let onUnlock: () async -> Void
    @ViewBuilder var banner: Banner
    @StateObject private var player = VoicePlayer()
    @State private var showHint = false
    @State private var unlocking = false

    var body: some View {
        VStack(spacing: 0) {
            ProfileHeroCard(profile: profile, introFinished: player.didPlay)
                .animation(.easeInOut(duration: 0.45), value: player.didPlay)
            VoiceBar(player: player, profile: profile)
                .padding(.top, -VoiceBar.overlap)
            banner.padding(.top, 8)
            if showHint && !player.didPlay {
                Text("Listen to the intro, then tap again to like.")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 8)
            }
            DiscoveryActions(pass: {
                player.stop()
                onPass()
            }, like: {
                onLikeAttempt()
                if player.didPlay {
                    unlock()
                } else {
                    showHint = true
                    if !player.isPlaying { player.toggle(urlString: profile.voiceUrl) }
                }
            })
            .padding(.top, 16)
            .disabled(unlocking)
        }
        .onChange(of: player.didPlay) { _, finished in
            if finished { unlock() }
        }
        .onDisappear { player.stop() }
    }

    private func unlock() {
        guard player.didPlay, !unlocking else { return }
        unlocking = true
        Task {
            await onUnlock()
            unlocking = false
        }
    }
}
