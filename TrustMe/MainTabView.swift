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
    @State private var tonightPeople: [Profile] = []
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
            case .tonight:
                TonightView(onStartSlapping: { selection = .discover },
                            onNearbyLoaded: { tonightPeople = $0 })
            case .muse: MuseDatesView()
            case .discover:
                DiscoverHubView(tonightPeople: $tonightPeople, showTonight: { selection = .tonight })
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

/// One continuous band. Only the upper edge dips behind the floating peach.
private struct PeachDockShape: Shape {
    static let ringSize: CGFloat = 66
    static let peachSize: CGFloat = 56
    static let lift: CGFloat = 3

    func path(in rect: CGRect) -> Path {
        let x = rect.midX
        let y = rect.minY
        let radius = min(23, rect.height / 2)
        let shoulder = Self.ringSize / 2 + 18
        let dip: CGFloat = 5
        var band = Path()
        band.move(to: CGPoint(x: rect.minX + radius, y: y))
        // Flat tangents at the shoulders and center keep the shallow dip
        // continuous behind the ring. The bottom edge stays unbroken.
        band.addLine(to: CGPoint(x: x - shoulder, y: y))
        band.addCurve(to: CGPoint(x: x, y: y + dip),
                      control1: CGPoint(x: x - shoulder + 20, y: y),
                      control2: CGPoint(x: x - 22, y: y + dip))
        band.addCurve(to: CGPoint(x: x + shoulder, y: y),
                      control1: CGPoint(x: x + 22, y: y + dip),
                      control2: CGPoint(x: x + shoulder - 20, y: y))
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
        .frame(height: 49)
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

    var body: some View {
        // Five equal columns; every icon+label group is centered
        // vertically in the standard 49pt bar, peach included.
        HStack(alignment: .center, spacing: 0) {
            tabButton(.tonight, title: "Tonight", icon: "flame.fill")
            tabButton(.muse, title: "M ass", icon: "sparkles")
            Button { selection = .discover } label: {
                DockPeachButton()
                    .shadow(color: Theme.apricot.opacity(selection == .discover ? 0.40 : 0), radius: 6)
                    .scaleEffect(selection == .discover && !reduceMotion ? 1.035 : 1)
                    .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.58), value: selection)
                    .frame(maxWidth: .infinity, minHeight: 49, maxHeight: 49)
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
        .frame(height: 49)
        .background { DockGlass() }
    }

    private func tabButton(_ tab: MainTab, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = selection == tab
        return Button { selection = tab } label: {
            VStack(spacing: 2) {
                if tab == .matches {
                    DoubleHeartIcon()
                } else if tab == .muse {
                    RobotIcon(isSelected: isSelected)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold))
                        .frame(height: 19)
                }
                Text(title)
                    .font(.system(.caption2, design: .rounded, weight: isSelected ? .heavy : .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(height: 13)
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle().fill(index == 1 ? Theme.peachDeep : Theme.peach)
                            .frame(width: index == 1 ? 5 : 3, height: index == 1 ? 5 : 3)
                    }
                }
                .opacity(isSelected ? 1 : 0)
            }
            .foregroundStyle(isSelected ? Color(hex: 0xA2352C) : Theme.ink)
            .shadow(color: .white.opacity(0.52), radius: 1, y: 1)
            .frame(maxWidth: .infinity, minHeight: 49, maxHeight: 49, alignment: .center)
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
/// Selection is still shown by the dock glow and dots, as on the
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
/// a tiny peach. Sized to the dock's 19pt icon row; selection is
/// shown by brighter eyes/fill plus the dock glow and dots.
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
