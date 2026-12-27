import SwiftUI

enum MainTab: Int {
    case tonight = 0
    case muse = 1
    case discover = 2
    case matches = 3
    case profile = 4
}

struct MainTabView: View {
    @State private var selection: MainTab = .tonight
    /// The dock must stay pinned to the physical bottom of the screen.
    /// A bottom safeAreaInset follows the keyboard safe area, so the
    /// dock used to ride up on top of the keyboard. Hide it while the
    /// keyboard is up (the keyboard covers that space anyway) and
    /// while a chat is open, so the chat input bar owns the bottom.
    @State private var keyboardVisible = false
    @State private var chatActive = false
    private var dockVisible: Bool { !keyboardVisible && !chatActive }

    var body: some View {
        ZStack {
            switch selection {
            case .tonight: TonightView(onStartSlapping: { selection = .discover })
            case .muse: MuseDatesView()
            case .discover: DiscoverHubView()
            case .matches: MatchesListView(dockHidden: $chatActive)
            case .profile: ProfileHomeView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Signed-in entry point: report the coarse location once after
        // login/onboarding. Discover loads await the same report, so
        // distances refresh as soon as it succeeds.
        .task { _ = await LocationManager.shared.reportLocationIfNeeded() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardVisible = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardVisible = false }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if dockVisible {
            PeachDock(selection: $selection)
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 2)
                .background {
                    Rectangle().fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .light)
                        .mask(LinearGradient(colors: [.clear, .white], startPoint: .top,
                                             endPoint: UnitPoint(x: 0.5, y: 0.35)))
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                }
            }
        }
    }
}

private struct PeachDock: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Binding var selection: MainTab

    var body: some View {
        // Five adjacent targets keep the center peach out of both neighboring tabs.
        HStack(spacing: 0) {
            tabButton(.tonight, title: "Tonight", icon: "flame.fill")
            tabButton(.muse, title: "M ass", icon: "sparkles")
            Button { selection = .discover } label: {
                GelMedallion(diameter: 52) { PeachMark(size: 26, dock: true) }
                    .background {
                        if selection == .discover {
                            RadialGradient(colors: [Theme.peach.opacity(0.82), Theme.apricot.opacity(0.44), .clear],
                                           center: .center, startRadius: 1, endRadius: 34)
                                .allowsHitTesting(false)
                        }
                    }
                    .offset(y: -3)
                    .frame(width: 58, height: 49)
                    .contentShape(Rectangle())
            }
            .buttonStyle(GelPressStyle())
            .accessibilityLabel("Slap")
            .accessibilityHint("Opens Discover")
            .accessibilityIdentifier("dock.peach")
            tabButton(.matches, title: "Match", icon: "heart.fill")
            tabButton(.profile, title: "Profile", icon: "person")
        }
        .padding(.horizontal, 5)
        .background {
            dockGlass
                .frame(height: 49)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var dockGlass: some View {
        let shape = RoundedRectangle(cornerRadius: 21)
        return ZStack {
            if reduceTransparency {
                shape.fill(Theme.tealDeep)
            } else {
                shape.fill(LinearGradient(colors: [Theme.glassBright.opacity(0.23), Theme.teal.opacity(0.26)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                    .glassEffect(.clear, in: shape)
                    .environment(\.colorScheme, .light)
            }
            GlassRim(shape: shape, width: 2.1)
        }
    }

    private func tabButton(_ tab: MainTab, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = selection == tab
        return Button { selection = tab } label: {
            VStack(spacing: 2) {
                if tab == .matches {
                    DoubleHeartIcon(isSelected: isSelected)
                } else if tab == .muse {
                    RobotIcon(isSelected: isSelected)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .frame(height: 19)
                }
                Text(title)
                    .font(.caption2.weight(isSelected ? .heavy : .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle().fill(index == 1 ? Theme.peach : Theme.glassMilk)
                            .frame(width: index == 1 ? 5 : 3, height: index == 1 ? 5 : 3)
                    }
                }
                .opacity(isSelected ? 1 : 0)
            }
            .foregroundStyle(.white)
            .shadow(color: Theme.lagoon.opacity(0.36), radius: 1, y: 1)
            .frame(maxWidth: .infinity, minHeight: 49)
            .background {
                if isSelected {
                    RadialGradient(colors: [Theme.peach.opacity(0.82), Theme.apricot.opacity(0.44), .clear],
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
/// Selection is still shown by the dock glow and dots, as on the
/// other tabs.
private struct DoubleHeartIcon: View {
    let isSelected: Bool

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
/// a tiny peach. Sized to the dock's 19pt icon row; selection is
/// shown by brighter eyes/fill plus the dock glow and dots.
private struct RobotIcon: View {
    let isSelected: Bool

    var body: some View {
        ZStack {
            // Antenna stem
            Capsule()
                .fill(.white.opacity(isSelected ? 0.95 : 0.8))
                .frame(width: 2, height: 4.5)
                .offset(y: -5.2)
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
                    .offset(x: 1.6, y: -2.6)
            }
            .opacity(isSelected ? 1 : 0.85)
            .offset(y: -8)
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
                .fill(.white.opacity(isSelected ? 0.24 : 0.1))
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(.white.opacity(isSelected ? 1 : 0.85), lineWidth: 1.8)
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
