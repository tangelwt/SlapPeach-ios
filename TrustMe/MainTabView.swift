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
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: 80)
            }

            PeachDock(selection: $selection)
                .padding(.horizontal, 14)
                .padding(.bottom, 3)
        }
    }
}

private struct PeachDock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selection: MainTab

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                tabButton(.tonight, title: "Tonight", icon: "flame.fill")
                tabButton(.discover, title: "Discover", icon: "safari")
                Color.clear.frame(width: 68)
                    .accessibilityHidden(true)
                tabButton(.matches, title: "Messages", icon: "bubble.left.and.bubble.right")
                tabButton(.profile, title: "Profile", icon: "person")
            }
            .padding(.horizontal, 6)
            .frame(height: 69)
            .background { DockGlass(shape: RoundedRectangle(cornerRadius: 27)) }

            peachButton
                .offset(y: -8)
        }
    }

    private func tabButton(_ tab: MainTab, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = selection == tab
        return Button {
            select(tab)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? Theme.peachHighlight : .white)
                    .shadow(color: isSelected ? Theme.accentWarm : .clear, radius: 7)
                Text(title)
                    .font(.caption2.weight(isSelected ? .heavy : .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Circle()
                    .fill(isSelected ? Theme.peachSoft : .clear)
                    .frame(width: 4, height: 4)
            }
            .shadow(color: Theme.lagoon.opacity(0.6), radius: 1, y: 1)
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var peachButton: some View {
        Button {
            select(.discover)
        } label: {
            ZStack {
                DockGlass(shape: Circle())
                    .frame(width: 68, height: 68)
                JellyGel(shape: Circle(), rim: 2.5)
                    .frame(width: 56, height: 56)
                PeachMark(size: 33)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Slap")
        .accessibilityHint("Opens Discover")
    }

    private func select(_ tab: MainTab) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.67)) {
            selection = tab
        }
    }
}

private struct DockGlass<Surface: InsettableShape>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: Surface

    var body: some View {
        ZStack {
            shape.fill(Theme.lagoon.opacity(0.34))
                .offset(y: 3)
                .shadow(color: Theme.lagoon.opacity(0.46), radius: 10, y: 5)

            if reduceTransparency {
                shape.fill(Theme.tealDeep)
            } else {
                shape.fill(Theme.tealDeep.opacity(0.28))
                    .glassEffect(.clear, in: shape)
            }

            GlassRim(shape: shape, width: 3.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
