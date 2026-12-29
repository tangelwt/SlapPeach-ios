import SwiftUI
import AVFoundation

private struct TabIsActiveKey: EnvironmentKey { static let defaultValue = true }
private struct LocationPendingKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var locationPending: Bool {
        get { self[LocationPendingKey.self] }
        set { self[LocationPendingKey.self] = newValue }
    }

    var tabIsActive: Bool {
        get { self[TabIsActiveKey.self] }
        set { self[TabIsActiveKey.self] = newValue }
    }
}

enum MainTab: Int {
    case tonight = 0
    case muse = 1
    case discover = 2
    case matches = 3
    case profile = 4
}

struct MainTabView: View {
    // Fixed home tab: every launch opens Discover (the peach page) so
    // people can swipe and hear voices immediately; the last tab is
    // intentionally not restored.
    @EnvironmentObject private var session: SessionStore
    @Environment(\.scenePhase) private var phase
    @State private var selection: MainTab = .discover
    @State private var tonightPeople: [Profile]?
    @State private var locationPending = true
    /// The dock must stay pinned to the physical bottom of the screen.
    /// A bottom safeAreaInset follows the keyboard safe area, so the
    /// dock used to ride up on top of the keyboard. Hide it while the
    /// keyboard is up (the keyboard covers that space anyway) and
    /// while a chat is open, so the chat input bar owns the bottom.
    @State private var showProfileIncomplete = false
    @State private var keyboardVisible = false
    @State private var chatActive = false
    private var dockVisible: Bool { !keyboardVisible && !chatActive }

    private var isChinese: Bool {
        Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true
    }
    private var profileIncompleteTitle: String {
        isChinese ? "先补齐资料再开始交友" : "Complete your profile first"
    }
    private var profileIncompleteAction: String {
        isChinese ? "去补齐资料" : "Complete my profile"
    }
    private var profileIncompleteCancel: String {
        isChinese ? "稍后再说" : "Not now"
    }
    private var profileIncompleteMessage: String {
        session.me?.completionHint() ?? profileIncompleteTitle
    }

    @ViewBuilder
    private func tabPage<Content: View>(_ tab: MainTab, @ViewBuilder content: () -> Content) -> some View {
        content()
            .environment(\.tabIsActive, selection == tab)
            .opacity(selection == tab ? 1 : 0)
            .allowsHitTesting(selection == tab)
            .accessibilityHidden(selection != tab)
    }

    var body: some View {
        // Keep every tab alive so switching shows the cached page
        // immediately instead of rebuilding it and waiting on the
        // network again. Inactive tabs stop polling and audio via
        // the tabIsActive environment value.
        ZStack {
            tabPage(.tonight) {
                TonightView(onStartSlapping: {
                                if session.canParticipate { selection = .discover }
                                else { showProfileIncomplete = true }
                            },
                            onNearbyLoaded: { tonightPeople = $0 },
                            onRecord: { selection = .profile })
            }
            tabPage(.muse) {
                MuseDatesView(onRecord: { selection = .profile }, onOpenMatches: { selection = .matches })
            }
            tabPage(.discover) {
                if session.canParticipate {
                    DiscoverHubView(tonightPeople: $tonightPeople, showTonight: { selection = .tonight }, onOpenMatches: { selection = .matches })
                } else {
                    VoicePreview(showTonight: { selection = .tonight }, record: { selection = .profile },
                                 isActive: selection == .discover)
                }
            }
            tabPage(.matches) { MatchesListView(dockHidden: $chatActive) }
            tabPage(.profile) { ProfileHomeView() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Start the clock and the first card alongside the shared location
        // report. A denial or timeout also releases the regular daily deck.
        .environment(\.locationPending, session.canParticipate && locationPending)
        .task(id: session.canParticipate) {
            guard session.canParticipate else {
                locationPending = true
                return
            }
            _ = await LocationManager.shared.reportLocationIfNeeded()
            if !Task.isCancelled { locationPending = false }
        }
        .task(id: phase) {
            guard phase == .active else { return }
            var foreground = true
            while !Task.isCancelled {
                do {
                    try await APIClient.shared.presence(foreground: foreground)
                    foreground = false
                } catch { /* Retry with the same state while the app is active. */ }
                try? await Task.sleep(for: .seconds(30))
            }
        }
        .onChange(of: session.canParticipate) { _, _ in tonightPeople = nil }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardVisible = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardVisible = false }
        }
        .alert(profileIncompleteTitle, isPresented: $showProfileIncomplete) {
            Button(profileIncompleteAction) { selection = .profile }
            Button(profileIncompleteCancel, role: .cancel) {}
        } message: {
            Text(profileIncompleteMessage)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if dockVisible {
                PeachDock(selection: $selection, onDiscover: {
                    if session.canParticipate { selection = .discover }
                    else { showProfileIncomplete = true }
                })
                    .padding(.horizontal, 14)
                    .padding(.top, 6)
                    .padding(.bottom, 2)
                    .background {
                        // Fade out the scrolling text without a solid footer.
                        Rectangle().fill(.ultraThinMaterial)
                            .opacity(0.32)
                            .environment(\.colorScheme, .light)
                            .mask(LinearGradient(colors: [.clear, .white], startPoint: .top,
                                                 endPoint: UnitPoint(x: 0.5, y: 0.45)))
                            .ignoresSafeArea(edges: .bottom)
                            .allowsHitTesting(false)
                    }
            }
        }
    }
}

/// One continuous band with a straight upper edge behind the floating peach.
private struct PeachDockShape: Shape {
    static let ringSize: CGFloat = 66
    static let peachSize: CGFloat = 56
    static let lift: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        let y = rect.minY
        let radius = min(23, rect.height / 2)
        var band = Path()
        band.move(to: CGPoint(x: rect.minX + radius, y: y))
        // Straight top edge: no notch or dip behind the peach ring.
        band.addLine(to: CGPoint(x: rect.maxX - radius, y: y))
        band.addArc(center: CGPoint(x: rect.maxX - radius, y: y + radius), radius: radius,
                    startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        band.addArc(center: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius), radius: radius,
                    startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        band.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        band.addArc(center: CGPoint(x: rect.minX + radius, y: rect.maxY - radius), radius: radius,
                    startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        band.addArc(center: CGPoint(x: rect.minX + radius, y: y + radius), radius: radius,
                    startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        band.closeSubpath()
        return band
    }
}

private struct DockGlass: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = PeachDockShape()
        ZStack {
            if reduceTransparency {
                shape.fill(Theme.glassBright)
            } else {
                shape.fill(LinearGradient(stops: [
                    .init(color: .white.opacity(0.58), location: 0),
                    .init(color: Theme.glassBright.opacity(0.33), location: 0.22),
                    .init(color: Theme.glass.opacity(0.27), location: 0.74),
                    .init(color: Theme.glassBright.opacity(0.45), location: 1)
                ], startPoint: .top, endPoint: .bottom))
                    .glassEffect(.clear, in: shape)
                    .clipShape(shape)
                    .environment(\.colorScheme, .light)
            }
            shape.stroke(LinearGradient(colors: [.white.opacity(0.76), .white.opacity(0.16),
                                                 Theme.tealDeep.opacity(0.28), .white.opacity(0.65)],
                                        startPoint: .top, endPoint: .bottom), lineWidth: 9)
                .blur(radius: 2.4)
                .clipShape(shape)
            shape.stroke(LinearGradient(
                colors: [.white, .white.opacity(0.38), .white.opacity(0.86)],
                startPoint: .top, endPoint: .bottom), lineWidth: 1.2)
        }
        .frame(height: 56)
        .shadow(color: Theme.lagoon.opacity(0.17), radius: 6, y: 4)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct DockPeachButton: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            Circle()
                .fill(reduceTransparency ? Theme.glassBright : .white.opacity(0.16))
                .overlay { GlassRim(shape: Circle(), width: 2.8) }
            Circle()
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.20),
                                                       .white.opacity(0.70)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                .padding(4.5)
            Image("PeachButton")
                .resizable()
                .interpolation(.high)
                .frame(width: PeachDockShape.peachSize, height: PeachDockShape.peachSize)
                .clipShape(Circle())
                .shadow(color: Theme.peachDeep.opacity(0.30), radius: 3, y: 2)
        }
        .frame(width: PeachDockShape.ringSize, height: PeachDockShape.ringSize)
        .shadow(color: Theme.lagoon.opacity(0.16), radius: 3, y: 2)
    }
}

private struct PeachDock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selection: MainTab
    var onDiscover: () -> Void = {}

    var body: some View {
        // Keep the four tabs centered. Only the peach floats above the glass.
        HStack(alignment: .center, spacing: 0) {
            tabButton(.tonight, title: "Tonight", icon: "flame.fill")
            tabButton(.muse, title: "M ass", icon: "sparkles")
            Button(action: onDiscover) {
                DockPeachButton()
                    .shadow(color: Theme.apricot.opacity(selection == .discover ? 0.40 : 0), radius: 6)
                    .scaleEffect(selection == .discover && !reduceMotion ? 1.035 : 1)
                    .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.58), value: selection)
                    .offset(y: -PeachDockShape.lift)
                    .frame(maxWidth: .infinity, minHeight: 64, maxHeight: 64)
                    .contentShape(Rectangle())
            }
            .buttonStyle(GelPressStyle())
            .accessibilityLabel("Slap")
            .accessibilityHint("Opens Discover")
            .accessibilityAddTraits(selection == .discover ? .isSelected : [])
            .accessibilityIdentifier("dock.peach")
            tabButton(.matches, title: "Match", icon: "heart")
            tabButton(.profile, title: "Profile", icon: "person.fill")
        }
        .padding(.horizontal, 5)
        .frame(height: 64)
        .background { DockGlass() }
    }

    private func tabButton(_ tab: MainTab, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = selection == tab
        return Button { selection = tab } label: {
            VStack(spacing: 3) {
                if tab == .matches {
                    DoubleHeartIcon()
                        .scaleEffect(1.343)
                        .frame(width: 35.7, height: 25.5)
                } else if tab == .muse {
                    RobotIcon(isSelected: isSelected)
                        .scaleEffect(1.343)
                        .frame(width: 35.7, height: 25.5)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 22.1, weight: .semibold))
                        .frame(height: 25.5)
                }
                Text(title)
                    .font(.system(.caption, design: .rounded, weight: isSelected ? .heavy : .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(height: 16)
            }
            .foregroundStyle(isSelected ? Color(hex: 0xA2352C) : Theme.ink)
            .shadow(color: .white.opacity(0.52), radius: 1, y: 1)
            .frame(maxWidth: .infinity, minHeight: 64, maxHeight: 64, alignment: .center)
            .background {
                if isSelected {
                    RadialGradient(colors: [Theme.peachSoft.opacity(0.64), Theme.peachHighlight.opacity(0.38), .clear],
                                   center: .center, startRadius: 1, endRadius: 32)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("dock.\(tab)")
    }
}

/// Match tab icon: a large outline heart with a small white solid
/// heart tucked at its lower-right, like the reference dock.
/// Selection is still shown by the dock glow, as on the
/// other tabs.
private struct DoubleHeartIcon: View {
    var body: some View {
        ZStack {
            Image(systemName: "heart")
                .font(.system(size: 17, weight: .semibold))
                .offset(x: -3.5, y: -1)
            Image(systemName: "heart.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: Theme.lagoon.opacity(0.45), radius: 1, y: 0.5)
                .offset(x: 7.5, y: 4.5)
        }
        .frame(width: 26, height: 19)
        .accessibilityHidden(true)
    }
}

/// M ass tab icon: simplified code-drawn version of the approved
/// jelly robot — round head, two glowing eyes, antenna topped with
/// a tiny peach. Scaled to fill the dock's 25.5pt icon row; selection is
/// shown by brighter eyes/fill plus the dock glow.
private struct RobotIcon: View {
    let isSelected: Bool

    var body: some View {
        ZStack {
            // Antenna stem
            Capsule()
                .fill(Theme.tealDeep)
                .frame(width: 2, height: 4.5)
                .offset(y: -4.6)
            // Tiny peach on the antenna: two lobes and a leaf
            ZStack {
                Circle().fill(Theme.apricot)
                    .frame(width: 4.6, height: 4.6)
                    .offset(x: -1.1)
                Circle().fill(Theme.peach)
                    .frame(width: 4.6, height: 4.6)
                    .offset(x: 1.1)
                Ellipse().fill(Color.green.opacity(0.9))
                    .frame(width: 3.4, height: 1.8)
                    .rotationEffect(.degrees(-24))
                    .offset(x: 1.6, y: -2.1)
            }
            .opacity(isSelected ? 1 : 0.85)
            .offset(y: -7)
            // Ears
            Capsule()
                .fill(Theme.peach.opacity(isSelected ? 0.95 : 0.7))
                .frame(width: 3, height: 6)
                .offset(x: -10.5, y: 3.2)
            Capsule()
                .fill(Theme.peach.opacity(isSelected ? 0.95 : 0.7))
                .frame(width: 3, height: 6)
                .offset(x: 10.5, y: 3.2)
            // Round head
            RoundedRectangle(cornerRadius: 6)
                .fill(Theme.tealDeep.opacity(isSelected ? 0.86 : 0.70))
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Theme.ink, lineWidth: 1.4)
                }
                .frame(width: 19, height: 12.5)
                .offset(y: 3.2)
            // Glowing eyes
            Circle().fill(Theme.apricot)
                .frame(width: 3.4, height: 3.4)
                .shadow(color: Theme.peach.opacity(isSelected ? 0.9 : 0.4), radius: isSelected ? 2 : 1)
                .offset(x: -4.2, y: 2.4)
            Circle().fill(Theme.apricot)
                .frame(width: 3.4, height: 3.4)
                .shadow(color: Theme.peach.opacity(isSelected ? 0.9 : 0.4), radius: isSelected ? 2 : 1)
                .offset(x: 4.2, y: 2.4)
            // Smile
            Path { path in
                path.addArc(center: CGPoint(x: 13, y: 14.6), radius: 2.6,
                            startAngle: .degrees(25), endAngle: .degrees(155), clockwise: false)
            }
            .stroke(Theme.peach, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            .frame(width: 26, height: 19)
        }
        .frame(width: 26, height: 19)
        .accessibilityHidden(true)
    }
}

// No account, network request or reaction is associated with the demo.
@MainActor
private final class SampleIntro: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    private let voice = AVSpeechSynthesizer()
    @Published var playing = false
    @Published var revealed = false

    override init() {
        super.init()
        voice.delegate = self
    }

    func play() {
        guard !playing else { return }
        let intro = AVSpeechUtterance(string: "嗨，我是小桃。周末我喜欢逛旧书店，找一家没去过的咖啡馆。你最喜欢哪家？")
        intro.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        playing = true
        voice.speak(intro)
    }

    func stop() {
        voice.stopSpeaking(at: .immediate)
        playing = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self, self.playing else { return }
            self.playing = false
            withAnimation(.easeOut(duration: 0.45)) { self.revealed = true }
        }
    }
}

private struct VoicePreview: View {
    @EnvironmentObject private var session: SessionStore
    let showTonight: () -> Void
    let record: () -> Void
    var isActive = true
    @StateObject private var sample = SampleIntro()

    var body: some View {
        JellyForm(page: .discover) {
            SlapPeachWordmark(style: .discover)
            VStack(spacing: 10) {
                Text("体验模式 · 虚构示例").editorTag()
                Image("PeachButton").resizable().scaledToFit()
                    .frame(height: 150)
                    .blur(radius: sample.revealed ? 0 : 10)
                    .accessibilityHidden(true)
                Text(sample.revealed ? "小桃 · 喜欢旧书店和咖啡" : "听完示例，揭开薄纱")
                    .font(.headline)
                Button {
                    if sample.playing { sample.stop() } else { sample.play() }
                } label: {
                    HStack {
                        Image(systemName: sample.playing ? "stop.fill" : "play.fill")
                        VoiceWaveform(isPlaying: sample.playing, barCount: 22, warm: true)
                        Text(sample.playing ? "停止" : "示例语音").fixedSize()
                    }
                    .frame(height: 30)
                    .padding(.horizontal, 8)
                }
                .buttonStyle(.jelly)
            }.profileCard()
            Text("这里是系统朗读的示例。照片和语音都保存后，你才能进入推荐、Slap 和匹配。")
                .font(.subheadline).profileCard()
            Button(session.me?.photos.isEmpty == true ? "去添加照片" : "去录语音，开启匹配", action: record)
                .buttonStyle(.jellyPrimary)
            Button("See Peach Hour", action: showTonight).buttonStyle(.jelly)
        }
        .onDisappear { sample.stop() }
        .onChange(of: isActive) { _, active in if !active { sample.stop() } }
    }
}
