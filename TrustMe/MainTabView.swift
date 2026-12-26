import SwiftUI

struct MainTabView: View {
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            Tab("Tonight", systemImage: "moon.stars.fill", value: 0) {
                TonightView(onStartSlapping: { selection = 1 })
            }
            Tab("Discover", systemImage: "flame.fill", value: 1) {
                DiscoverHubView()
            }
            Tab("Likes", systemImage: "heart.fill", value: 2) {
                LikesYouView()
            }
            Tab("Matches", systemImage: "bubble.left.and.bubble.right.fill", value: 3) {
                MatchesListView()
            }
            Tab("Profile", systemImage: "person.crop.circle", value: 4) {
                ProfileHomeView()
            }
        }
        .tabBarMinimizeBehavior(.never)
        // Signed-in entry point: report the coarse location once after
        // login/onboarding. Discover loads await the same report, so
        // distances refresh as soon as it succeeds.
        .task { _ = await LocationManager.shared.reportLocationIfNeeded() }
    }
}
