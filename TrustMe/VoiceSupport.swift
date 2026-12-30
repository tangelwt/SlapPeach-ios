import AVFoundation
import AudioToolbox
import SwiftUI
import UIKit

@MainActor
final class VoicePlayer: ObservableObject {
    @Published var isPlaying = false
    /// True only after the intro has played to the end.
    /// Starting or pausing playback does not unlock anything.
    @Published var didPlay = false
    /// Seconds actually played (pauses excluded). Slap unlocks at 3s,
    /// or at the end for clips shorter than that.
    @Published var playedSeconds: TimeInterval = 0
    private static let slapThreshold: TimeInterval = 3
    var canSlap: Bool { didPlay || playedSeconds >= Self.slapThreshold }
    var secondsUntilSlap: Int {
        canSlap ? 0 : Int(ceil(Self.slapThreshold - playedSeconds))
    }
    static func isShortIntro(_ duration: TimeInterval?) -> Bool {
        guard let duration, duration > 0 else { return false }
        return duration < slapThreshold
    }
    /// Whole seconds left while the intro is playing or paused mid-clip.
    @Published var remainingSeconds = 0
    @Published var durationSeconds = 0
    @Published var loadFailed = false
    private var player: AVPlayer?
    private var currentURL: String?
    private var localFile: URL?
    private var endObserver: NSObjectProtocol?
    private var tickTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private var hintedSeconds = 15
    private var segmentStarted: Date?
    private var elapsedBeforePause: TimeInterval = 0

    func displayedSeconds(totalHint: Int) -> Int {
        let total = max(1, totalHint)
        if didPlay { return 0 }
        if isPlaying || elapsedBeforePause > 0 || segmentStarted != nil {
            return remainingSeconds
        }
        return total
    }

    func toggle(urlString: String?, hintedSeconds: Double? = nil) {
        if let hintedSeconds, hintedSeconds > 0 {
            self.hintedSeconds = max(1, Int(hintedSeconds.rounded()))
        }
        guard let urlString, !urlString.isEmpty else { return }
        if isPlaying {
            // Pause mid-intro: not finished, stays locked.
            player?.pause()
            freezeElapsed()
            isPlaying = false
            refreshRemaining()
            return
        }
        if player != nil, currentURL == urlString, !didPlay {
            // Resume the same intro where it paused.
            player?.play()
            isPlaying = true
            segmentStarted = Date()
            startTicking()
            return
        }
        loadTask?.cancel()
        loadTask = Task { await start(urlString: urlString) }
    }

    func stop() {
        loadTask?.cancel()
        player?.pause()
        freezeElapsed()
        isPlaying = false
        tickTask?.cancel()
        tickTask = nil
        refreshRemaining()
    }

    private func start(urlString: String) async {
        loadFailed = false
        remainingSeconds = hintedSeconds
        durationSeconds = hintedSeconds
        elapsedBeforePause = 0
        playedSeconds = 0
        segmentStarted = nil
        do {
            let file: URL
            if let recording = URL(string: urlString), recording.isFileURL {
                // VoiceRecorder owns this file until save/discard. The player
                // only deletes files it downloaded itself.
                guard FileManager.default.isReadableFile(atPath: recording.path) else {
                    throw APIClientError.invalidResponse
                }
                file = recording
            } else {
                file = try await downloadIntro(urlString)
            }
            guard !Task.isCancelled else { return }
            playLocalFile(file, sourceURL: urlString)
        } catch {
            guard !Task.isCancelled else { return }
            isPlaying = false
            loadFailed = true
        }
    }

    /// Live media needs the signed-in session. AVPlayer's private
    /// header key is unreliable, so download with URLSession first
    /// (Authorization header only) and play the local file.
    private func downloadIntro(_ urlString: String) async throws -> URL {
        guard let url = APIConfig.mediaURL(urlString) else {
            throw APIClientError.invalidResponse
        }
        var request = APIClient.shared.authorizedMediaRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), data.count > 32 else {
            throw APIClientError.invalidResponse
        }
        if data.first == UInt8(ascii: "{") {
            throw APIClientError.invalidResponse
        }
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("intro-\(UUID().uuidString).m4a")
        try data.write(to: file, options: .atomic)
        if let localFile { try? FileManager.default.removeItem(at: localFile) }
        localFile = file
        return file
    }

    private func playLocalFile(_ file: URL, sourceURL: String) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        removeObservers()
        let item = AVPlayerItem(url: file)
        player = AVPlayer(playerItem: item)
        currentURL = sourceURL
        didPlay = false
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isPlaying = false
                self?.didPlay = true
                self?.playedSeconds = max(self?.playedSeconds ?? 0, Double(max(1, self?.hintedSeconds ?? 1)))
                self?.remainingSeconds = 0
                self?.segmentStarted = nil
                self?.tickTask?.cancel()
                self?.tickTask = nil
            }
        }
        player?.play()
        isPlaying = true
        elapsedBeforePause = 0
        playedSeconds = 0
        remainingSeconds = hintedSeconds
        durationSeconds = hintedSeconds
        segmentStarted = Date()
        startTicking()
    }

    private func startTicking() {
        tickTask?.cancel()
        refreshRemaining()
        // Wall clock only. Asking AVPlayer for currentTime on the main
        // thread deadlocks against the media pipeline and freezes the UI.
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                self?.refreshRemaining()
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, self.isPlaying else { break }
            }
        }
    }

    private func refreshRemaining() {
        let duration = Double(max(1, hintedSeconds))
        durationSeconds = max(1, hintedSeconds)
        let played = elapsedBeforePause + (segmentStarted.map { Date().timeIntervalSince($0) } ?? 0)
        playedSeconds = played
        remainingSeconds = max(0, Int(ceil(duration - played)))
        if didPlay { remainingSeconds = 0 }
        if isPlaying, remainingSeconds == 0, played + 0.15 < duration {
            remainingSeconds = 1
        }
    }

    private func freezeElapsed() {
        if let segmentStarted {
            elapsedBeforePause += Date().timeIntervalSince(segmentStarted)
        }
        segmentStarted = nil
    }

    private func removeObservers() {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        tickTask?.cancel()
        tickTask = nil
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
    @Environment(\.tabIsActive) private var tabIsActive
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
                        .blur(radius: player.canSlap || Theme.debugNoBlur ? 0 : 7)
                    VStack(spacing: 6) {
                        Image(systemName: player.canSlap ? "lock.open.fill" : "lock.fill")
                            .font(.title3.bold())
                        Text(LocalizedStringKey(player.canSlap ? "Photo ready to unlock" : "Listen to unlock the photo"))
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
                .animation(.easeInOut(duration: 0.45), value: player.canSlap)
            }

            VoiceWaveform(isPlaying: player.isPlaying)

            Button {
                player.toggle(urlString: profile.voiceUrl, hintedSeconds: profile.voiceSeconds)
            } label: {
                HStack {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    Text(LocalizedStringKey(player.isPlaying ? "Pause intro" : "Play intro"))
                    Spacer()
                    Text("\(player.displayedSeconds(totalHint: Int(profile.voiceSeconds ?? 15)))s")
                        .foregroundStyle(Theme.ink.opacity(0.7))
                        .monospacedDigit()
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
                .disabled(!player.canSlap)
                .controlSize(.large)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .jellyGlass(cornerRadius: 28)
        .onDisappear { player.stop() }
        .onChange(of: tabIsActive) { _, active in if !active { player.stop() } }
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
            player.toggle(urlString: profile.voiceUrl, hintedSeconds: profile.voiceSeconds)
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
                Text(verbatim: voiceClock)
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
        .overlay(alignment: .bottom) {
            if player.loadFailed {
                Text("Could not play this intro.")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.peachDeep)
                    .offset(y: 16)
            }
        }
    }

    private var voiceClock: String {
        let total = max(1, Int((profile.voiceSeconds ?? 15).rounded()))
        return "0:\(String(format: "%02d", player.displayedSeconds(totalHint: total)))"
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

/// Pass is immediately available and leaves the veil on. Listening
/// does not reveal the photo; only tapping Slap after at least 3
/// seconds of playback lifts the veil.

/// Short synthesized "oops" fall for Pass. Generated in code, no
/// bundled or third-party audio asset.
enum PassSound {
    private static var player: AVAudioPlayer?
    static func playOops() {
        let sampleRate = 44100.0
        let duration = 0.28
        let frames = Int(sampleRate * duration)
        var data = Data()
        func appendLE<T: FixedWidthInteger>(_ value: T) { var v=value.littleEndian; withUnsafeBytes(of:&v){data.append(contentsOf:$0)} }
        data.append("RIFF".data(using:.ascii)!); appendLE(UInt32(36+frames*2)); data.append("WAVEfmt ".data(using:.ascii)!)
        appendLE(UInt32(16)); appendLE(UInt16(1)); appendLE(UInt16(1)); appendLE(UInt32(sampleRate)); appendLE(UInt32(sampleRate*2)); appendLE(UInt16(2)); appendLE(UInt16(16))
        data.append("data".data(using:.ascii)!); appendLE(UInt32(frames*2))
        for i in 0..<frames {
            let p=Double(i)/Double(frames)
            let freq=520.0-260.0*p
            let env=sin(.pi*p)
            let phase: Double = 2.0 * Double.pi * freq * Double(i) / sampleRate
            let value: Double = sin(phase) * env * 0.35
            let clamped: Double = max(-1.0, min(1.0, value))
            let sample = Int16(clamped * 32767.0)
            appendLE(sample)
        }
        player=try? AVAudioPlayer(data:data); player?.volume=0.7; player?.play()
    }
}

/// Keep one photo, one voice bar and the same layout for the entire profile.
/// Only switching to another person creates a new card.
struct DiscoveryProfileCard<Banner: View>: View {
    @Environment(\.tabIsActive) private var tabIsActive
    let profile: Profile
    let onLikeAttempt: () -> Void
    let onPass: () -> Void
    let onLike: (_ swiped: Bool) -> Void
    let onUnlock: () async -> Void
    @ViewBuilder var banner: Banner
    @StateObject private var player = VoicePlayer()
    @State private var showHint = false
    @State private var unlocking = false
    @State private var drag = CGSize.zero
    @State private var showBio = false
    @ScaledMetric(relativeTo: .subheadline) private var bioHeight: CGFloat = 32
    private var hasDetails: Bool {
        !profile.isLocked && (!profile.bio.isEmpty || !profile.prompts.isEmpty)
    }

    var body: some View {
        VStack(spacing: 0) {
            ProfileHeroCard(profile: profile, slapReady: player.canSlap, aspectRatio: 0.84,
                            keepIntroCrop: true, captionInset: hasDetails ? bioHeight : 0)
                .animation(.easeInOut(duration: 0.45), value: player.canSlap)
                .overlay {
                    HorizontalSwipeCatcher(
                        onChanged: { width in
                            drag = CGSize(width: width, height: 0)
                        },
                        onEnded: { width in
                            finishSwipe(width)
                        }
                    )
                }
                .overlay(alignment: .bottomLeading) { bioPreview }
                .overlay { listeningHint }
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / 18)))
                .highPriorityGesture(swipeGesture)
                .overlay(alignment: .topLeading) {
                    if drag.width < -40 {
                        swipeStamp("Pass", color: .white)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if drag.width > 40 {
                        swipeStamp(profile.isLocked ? "Slap" : "Kiss", color: Theme.accentWarm)
                    }
                }
            VoiceBar(player: player, profile: profile)
                .padding(.top, -VoiceBar.overlap)
            Spacer(minLength: 8)
            banner
            Spacer(minLength: 8)
            DiscoveryActions(revealing: profile.isLocked, pass: {
                player.stop()
                onPass()
            }, like: {
                tryLike(swiped: false)
            })
            .disabled(unlocking)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: player.canSlap) {
            if player.canSlap { showHint = false }
        }
        .onChange(of: profile.isLocked) {
            player.stop()
            showHint = false
            drag = .zero
        }
        .onDisappear { player.stop() }
        .onChange(of: tabIsActive) { _, active in if !active { player.stop() } }
    }

    @ViewBuilder private var listeningHint: some View {
        if profile.isLocked && showHint && !player.canSlap && !player.loadFailed {
            Group {
                if VoicePlayer.isShortIntro(profile.voiceSeconds) {
                    Text("Finish listening to Slap")
                } else {
                    Text("Just \(player.secondsUntilSlap)s more to Slap")
                        .monospacedDigit()
                }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: Capsule())
            .allowsHitTesting(false)
        }
    }

    // Reuse the revealed caption for both the bio and prompt answers.
    @ViewBuilder private var bioPreview: some View {
        if hasDetails {
            Button { showBio = true } label: {
                HStack {
                    Text(profile.bio.isEmpty ? (profile.prompts.first?.answer ?? "") : profile.bio)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.bold())
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .frame(height: bioHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.bottom, VoiceBar.overlap + 9)
            .sheet(isPresented: $showBio) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !profile.bio.isEmpty { Text(profile.bio) }
                        ForEach(profile.prompts) { prompt in
                            PromptCard(prompt: prompt)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
                }
                .background(Color(hex: 0xF3FFF8))
                .environment(\.colorScheme, .light)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private func tryLike(swiped: Bool) {
        guard !unlocking else { return }
        if !profile.isLocked {
            player.stop()
            onLike(swiped)
        } else if player.canSlap {
            // Slap is the reveal: hand-slaps-peach animation, haptic,
            // then lift the veil. Pass never triggers any of these.
            onLikeAttempt()
            Haptics.peachSlap()
            unlock()
        } else {
            showHint = true
            if !player.isPlaying { player.toggle(urlString: profile.voiceUrl, hintedSeconds: profile.voiceSeconds) }
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 18)
            .onChanged { value in
                let translation = value.translation
                if abs(translation.width) > abs(translation.height) {
                    drag = CGSize(width: translation.width, height: 0)
                }
            }
            .onEnded { value in
                finishSwipe(value.translation.width, vertical: value.translation.height)
            }
    }

    private func finishSwipe(_ width: CGFloat, vertical: CGFloat = 0) {
        guard !unlocking else { drag = .zero; return }
        if width > 90, width > abs(vertical) {
            withAnimation(.spring) { drag = .zero }
            tryLike(swiped: true)
        } else if width < -90, -width > abs(vertical) {
            player.stop()
            withAnimation(.spring) { drag = .zero }
            onPass()
        } else {
            withAnimation(.spring) { drag = .zero }
        }
    }

    private func swipeStamp(_ text: String, color: Color) -> some View {
        Text(verbatim: text)
            .font(.title.bold())
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(color)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color, lineWidth: 3))
            .padding(24)
    }

    private func unlock() {
        guard player.canSlap, !unlocking else { return }
        unlocking = true
        Task {
            await onUnlock()
            unlocking = false
        }
    }
}

/// Horizontal pans on the photo. UIKit is used because a SwiftUI drag
/// inside the Discover page was losing to the surrounding scroll views.
struct HorizontalSwipeCatcher: UIViewRepresentable {
    var onChanged: (CGFloat) -> Void
    var onEnded: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onChanged: onChanged, onEnded: onEnded)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handle(_:)))
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = false
        view.addGestureRecognizer(pan)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onChanged = onChanged
        context.coordinator.onEnded = onEnded
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onChanged: (CGFloat) -> Void
        var onEnded: (CGFloat) -> Void

        init(onChanged: @escaping (CGFloat) -> Void, onEnded: @escaping (CGFloat) -> Void) {
            self.onChanged = onChanged
            self.onEnded = onEnded
        }

        @objc func handle(_ pan: UIPanGestureRecognizer) {
            let width = pan.translation(in: pan.view).x
            switch pan.state {
            case .changed:
                onChanged(width)
            case .ended, .cancelled, .failed:
                onEnded(width)
            default:
                break
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
