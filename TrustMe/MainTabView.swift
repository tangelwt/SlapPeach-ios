import SwiftUI

enum MainTab: Int {
    case tonight = 0
    case discover = 1
    case matches = 2
    case profile = 3
}

/// Custom glass dock from the Tonight mockup, with a raised center Slap button.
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
                Color.clear.frame(height: 108)
            }

            mockTabBar
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private var mockTabBar: some View {
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                tabButton(.tonight, title: "Tonight", icon: "flame.fill")
                tabButton(.discover, title: "Discover", icon: "safari")
                Color.clear.frame(width: 84)
                tabButton(.matches, title: "Messages", icon: "bubble.left.and.bubble.right")
                tabButton(.profile, title: "Profile", icon: "person")
            }
            .padding(.horizontal, 8)
            .padding(.top, 14)
            .padding(.bottom, 22)
            .frame(height: 88)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .fill(Theme.glassShade.opacity(0.50))
                        .offset(y: 6)
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Theme.glassBright.opacity(0.82),
                                    Theme.glass.opacity(0.55),
                                    Theme.tealLight.opacity(0.42),
                                    Theme.glassShade.opacity(0.38),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.78), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(2)
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.95), Theme.glass.opacity(0.4), Theme.glassShade.opacity(0.5)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.8
                        )
                }
            }
            .shadow(color: Theme.glassShade.opacity(0.38), radius: 14, y: 8)
            .padding(.horizontal, 14)

            slapButton
                .offset(y: -26)
        }
        .padding(.top, 26)
        .padding(.bottom, 8)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tabButton(_ tab: MainTab, title: String, icon: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.62)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .shadow(color: selection == tab ? Theme.peach.opacity(0.8) : .clear, radius: 8)
                Text(title)
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(selection == tab ? Theme.peach : Color.white.opacity(0.92))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }

    private var slapButton: some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.55)) {
                selection = .discover
            }
        } label: {
            ZStack {
                Circle()
                    .fill(Theme.peachDeep.opacity(0.55))
                    .frame(width: 76, height: 76)
                    .offset(y: 6)
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 84, height: 84)
                Circle()
                    .stroke(Color.white.opacity(0.7), lineWidth: 3)
                    .frame(width: 84, height: 84)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.peachHighlight, Theme.peachSoft, Theme.peach, Theme.peachDeep],
                            center: .topLeading,
                            startRadius: 4,
                            endRadius: 70
                        )
                    )
                    .frame(width: 70, height: 70)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.7), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                    .frame(width: 64, height: 64)
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.peachDeep.opacity(0.45), radius: 2, y: 1)
            }
            .shadow(color: Theme.peachDeep.opacity(0.45), radius: 12, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Slap")
    }
}
