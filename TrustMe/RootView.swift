import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        Group {
            if !session.bootstrapped {
                ZStack {
                    ScreenBackground()
                    ProgressView("Loading Slap Peach")
                }
            } else if !session.isSignedIn {
                WelcomeView()
            } else if session.needsOnboarding {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
        .task { await session.bootstrap() }
    }
}
