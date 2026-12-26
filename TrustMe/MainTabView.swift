import SwiftUI

/// Custom jelly tab bar, no Apple liquid glass.
struct MainTabView: View {
    @State private var selection = 0

    private let tabs: [(title: LocalizedStringKey, icon: String)] = [
        ("Tonight", "moon.stars.fill"),
        ("Discover", "flame.fill"),
        ("Likes", "heart.fill"),
        ("Matches", "bubble.left.and.bubble.right.fill"),
        ("Profile", "person.crop.circle.fill"),
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selection {
                case 0: TonightView()
                case 1: DiscoverHubView()
                case 2: LikesYouView()
                case 3: MatchesListView()
                default: ProfileHomeView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: 84)
            }

            jellyTabBar
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
        }
    }

    private var jellyTabBar: some View {
        HStack(spacing: 4) {
            ForEach(tabs.indices, id: \.self) { index in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        selection = index
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tabs[index].icon)
                            .font(.system(size: 20, weight: .semibold))
                        Text(tabs[index].title)
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(selection == index ? .white : Theme.ink.opacity(0.75))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if selection == index {
                            Capsule().fill(Theme.peachGradient)
                                .overlay {
                                    Capsule()
                                        .fill(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0)], startPoint: .top, endPoint: .center))
                                        .padding(2)
                                }
                                .shadow(color: Theme.accent.opacity(0.45), radius: 8, y: 4)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background {
            Capsule().fill(Theme.jellyFill)
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.95), Theme.tealDeep.opacity(0.4)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.8
                )
                .allowsHitTesting(false)
        }
        .shadow(color: Theme.tealDeep.opacity(0.4), radius: 16, y: 8)
    }
}
