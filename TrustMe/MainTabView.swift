import SwiftUI

enum MainTab: Int {
    case tonight = 0
    case discover = 1
    case matches = 2
    case profile = 3
}

struct MainTabView: View {
    @State private var selection: MainTab = .tonight

    var body: some View {
        ZStack {
            switch selection {
            case .tonight: TonightView(onStartSlapping: { selection = .discover })
            case .discover: DiscoverHubView()
            case .matches: MatchesListView()
            case .profile: ProfileHomeView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Signed-in entry point: report the coarse location once after
        // login/onboarding. Discover loads await the same report, so
        // distances refresh as soon as it succeeds.
        .task { _ = await LocationManager.shared.reportLocationIfNeeded() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PeachDock(selection: $selection)
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .padding(.bottom, 3)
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

private struct PeachDock: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Binding var selection: MainTab

    var body: some View {
        // Five adjacent targets keep the center peach out of both neighboring tabs.
        HStack(spacing: 0) {
            tabButton(.tonight, title: "Tonight", icon: "flame.fill")
            tabButton(.discover, title: "Discover", icon: "safari")
            Button { selection = .discover } label: {
                GelMedallion(diameter: 64) { PeachMark(size: 32, dock: true) }
                    .offset(y: -3)
                    .frame(width: 68, height: 64)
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
                .frame(height: 58)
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
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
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
            .frame(maxWidth: .infinity, minHeight: 58)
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
