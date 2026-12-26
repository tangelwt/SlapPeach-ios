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
            PeachDock(selection: $selection)
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 3)
                .background {
                    // Blur scrolling text before it reaches the transparent dock.
                    Rectangle().fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .light)
                        .overlay(Theme.teal.opacity(0.55))
                        .ignoresSafeArea(edges: .bottom)
                        .mask(LinearGradient(colors: [.clear, .white], startPoint: .top,
                                             endPoint: UnitPoint(x: 0.5, y: 0.28))
                            .ignoresSafeArea(edges: .bottom))
                }
        }
    }
}

private struct PeachDock: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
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
            .frame(height: 62)
            .background {
                let shape = RoundedRectangle(cornerRadius: 22)
                if reduceTransparency {
                    shape.fill(Theme.tealDeep)
                } else {
                    shape.fill(LinearGradient(
                        colors: [Theme.peachSoft.opacity(0.44), Theme.glass.opacity(0.23), Theme.teal.opacity(0.32)],
                        startPoint: .leading, endPoint: .trailing
                    ))
                    .glassEffect(.clear, in: shape)
                }
                GlassRim(shape: shape, width: 3.2)
            }

            peachButton
                .offset(y: -3)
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
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle().fill(index == 1 ? Theme.peach : Theme.glassMilk)
                            .frame(width: index == 1 ? 5 : 3, height: index == 1 ? 5 : 3)
                    }
                }
                .opacity(isSelected ? 1 : 0)
            }
            .background {
                if isSelected {
                    RadialGradient(colors: [Theme.peach.opacity(0.94), Theme.apricot.opacity(0.4), .clear],
                                   center: .center, startRadius: 1, endRadius: 34)
                        .frame(width: 68, height: 58)
                }
            }
            .shadow(color: Theme.lagoon.opacity(0.42), radius: 1, y: 1)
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
            GelMedallion(diameter: 68) {
                PeachMark(size: 34, dock: true)
            }
            .contentShape(Circle())
        }
        .buttonStyle(GelPressStyle())
        .accessibilityLabel("Slap")
        .accessibilityHint("Opens Discover")
    }

    private func select(_ tab: MainTab) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.67)) {
            selection = tab
        }
    }
}
