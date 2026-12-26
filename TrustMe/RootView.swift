import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        Group {
            if !session.bootstrapped {
                ZStack {
                    ScreenBackground()
                    ProgressView("Loading Slap Peach")
                        .tint(.white)
                }
            } else if !session.isSignedIn {
                WelcomeView()
            } else if session.needsOnboarding, let profile = session.me {
                ProfileEditor(profile: profile, onboarding: true)
            } else {
                MainTabView()
            }
        }
        .task { await session.bootstrap() }
    }
}
