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
            } else if let error = session.restoreError {
                ZStack {
                    ScreenBackground()
                    VStack(spacing: 14) {
                        Text("暂时无法恢复登录").font(.headline)
                        Text(error).font(.footnote)
                        Button("重试") { Task { await session.bootstrap() } }
                            .buttonStyle(.jellyPrimary)
                    }
                    .padding()
                }
            } else if !session.isSignedIn {
                WelcomeView()
            } else if session.me?.legal?.accepted != true {
                LegalReviewScreen().id(session.me?.id)
            } else if session.needsOnboarding, let profile = session.me {
                ProfileEditor(profile: profile, onboarding: true)
            } else {
                MainTabView()
            }
        }
        .fontDesign(.rounded)
        .environment(\.locale, Locale(identifier: "zh-Hans"))
        .task { await session.bootstrap() }
        // Presented once here, above the welcome/sign-in navigation stack,
        // so the two SocialSignInButtons instances cannot double-present.
        // Swipe-down abandons the pending link.
        .sheet(isPresented: Binding(
            get: { session.pendingLink != nil },
            set: { if !$0 { session.cancelPendingLink() } }
        )) {
            OAuthLinkSheet()
        }
    }
}
