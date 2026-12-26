import SwiftUI

enum MainTab: Int {
    case tonight = 0
    case discover = 1
    case matches = 2
    case profile = 3
}

/// Jelly tab bar with a raised center Slap button.
struct MainTabView: View {
    @State private var selection: MainTab = .tonight

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selection {
                case .tonight: TonightView()
                case .discover: DiscoverHubView()
                case .matches: MatchesListView()
                case .profile: ProfileHomeView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: 96)
            }

            jellyTabBar
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
    }

    private var jellyTabBar: some View {
        HStack(alignment: .bottom, spacing: 0) {
            tabButton(.tonight, title: "Tonight", icon: "moon.stars.fill")
            tabButton(.discover, title: "Discover", icon: "flame.fill")
            slapButton
            tabButton(.matches, title: "Matches", icon: "bubble.left.and.bubble.right.fill")
            tabButton(.profile, title: "Profile", icon: "person.crop.circle.fill")
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay { Capsule().fill(Theme.jellyGlassFill) }
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.95), Theme.tealDeep.opacity(0.28)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.8
                )
                .allowsHitTesting(false)
        }
        .shadow(color: Theme.tealDeep.opacity(0.28), radius: 16, y: 8)
    }

    private func tabButton(_ tab: MainTab, title: LocalizedStringKey, icon: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.62)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(selection == tab ? .white : Theme.ink.opacity(0.78))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background {
                if selection == tab {
                    Capsule().fill(Theme.peachGradient)
                        .overlay {
                            Capsule()
                                .fill(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0)], startPoint: .top, endPoint: .center))
                                .padding(2)
                        }
                        .shadow(color: Theme.accent.opacity(0.4), radius: 8, y: 4)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var slapButton: some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) {
                selection = .discover
            }
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    Circle()
                        .fill(Theme.peachGradient)
                        .frame(width: 62, height: 62)
                        .overlay {
                            Circle()
                                .fill(LinearGradient(colors: [.white.opacity(0.55), .clear], startPoint: .top, endPoint: .center))
                                .padding(3)
                        }
                        .overlay {
                            Circle().stroke(Color.white.opacity(0.8), lineWidth: 2)
                        }
                        .shadow(color: Theme.accent.opacity(0.5), radius: 12, y: 6)
                    PeachMark(size: 30)
                }
                Text("Slap")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(.white)
            }
            .offset(y: -18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Slap")
    }
}
