import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        Group {
            if !session.bootstrapped {
                ZStack {
                    ScreenBackground()
                    VStack(spacing: 16) {
                        Image("PeachButton").resizable().frame(width: 82, height: 82)
                            .accessibilityHidden(true)
                        ProgressView("Loading Slap Peach").tint(.white).foregroundStyle(.white)
                    }
                }
            } else if !session.isSignedIn {
                WelcomeView()
            } else if session.needsOnboarding, let profile = session.me {
                ProfileEditor(profile: profile, onboarding: true)
            } else {
                MainTabView()
            }
        }
        .fontDesign(.rounded)
        .environment(\.locale, Locale(identifier: "zh-Hans"))
        .task { await session.bootstrap() }
    }
}
