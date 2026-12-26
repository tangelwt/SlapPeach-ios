import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        Group {
            if !session.bootstrapped {
                ZStack {
                    ScreenBackground()
                    ProgressView("Loading Trust Me")
                }
            } else if !session.isSignedIn {
                WelcomeView()
            } else if session.needsOnboarding {
                OnboardingView()
            } else {
                MainTabView()
            }
        }
        .environment(\.locale, Locale(identifier: "zh-Hans"))
        .task { await session.bootstrap() }
    }
}
