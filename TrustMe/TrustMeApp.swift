import SwiftUI

@main
struct TrustMeApp: App {
    @StateObject private var session = SessionStore()
    @StateObject private var release = MobileRelease.shared
    @Environment(\.scenePhase) private var phase

    init() {
        // This product ships in Simplified Chinese, even if the phone is English.
        UserDefaults.standard.set(["zh-Hans"], forKey: "AppleLanguages")
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environmentObject(release)
                .environment(\.locale, Locale(identifier: "zh-Hans"))
                .tint(Theme.accent)
                .task(id: phase == .active) {
                    if phase == .active { await release.refresh() }
                }
                .onChange(of: phase) { _, phase in
                    if phase == .background && session.me?.legal?.accepted == true {
                        SlapPeachRefresh.schedule()
                    }
                }
        }
        .backgroundTask(.appRefresh(SlapPeachRefresh.identifier)) {
            async let configRefresh: Void = release.refresh()
            await SlapPeachRefresh.run(session: session)
            await configRefresh
        }
    }
}
