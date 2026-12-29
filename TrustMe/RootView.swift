import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: SessionStore

    var body: some View {
        Group {
            if let error = session.restoreError, session.me == nil {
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
            } else if session.token == nil {
                WelcomeView()
            } else if let me = session.me, me.legal?.accepted != true {
                LegalReviewScreen().id(me.id)
            } else if session.needsOnboarding, let profile = session.me {
                ProfileEditor(profile: profile, onboarding: true)
            } else {
                // Local session present: home immediately, bootstrap()
                // confirms with the server in the background.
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
