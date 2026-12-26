import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            Tab("Tonight", systemImage: "moon.stars.fill") {
                TonightView()
            }
            Tab("Discover", systemImage: "flame.fill") {
                DiscoverHubView()
            }
            Tab("Likes", systemImage: "heart.fill") {
                LikesYouView()
            }
            Tab("Matches", systemImage: "bubble.left.and.bubble.right.fill") {
                MatchesListView()
            }
            Tab("Profile", systemImage: "person.crop.circle") {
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
