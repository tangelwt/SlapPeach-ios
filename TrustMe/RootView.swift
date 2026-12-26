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
        // Simplified Chinese for checking, regardless of phone language.
        .environment(\.locale, Locale(identifier: "zh-Hans"))
        .task { await session.bootstrap() }
    }
}
