import SwiftUI

@main
struct TrustMeApp: App {
    @StateObject private var session = SessionStore()
    @Environment(\.scenePhase) private var phase

    init() {
        // This product ships in Simplified Chinese, even if the phone is English.
        UserDefaults.standard.set(["zh-Hans"], forKey: "AppleLanguages")
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environment(\.locale, Locale(identifier: "zh-Hans"))
                .tint(Theme.accent)
                .onChange(of: phase) { _, phase in
                    if phase == .background && session.me?.legal?.accepted == true {
                        SlapPeachRefresh.schedule()
                    }
                }
        }
        .backgroundTask(.appRefresh(SlapPeachRefresh.identifier)) {
            await SlapPeachRefresh.run(session: session)
        }
    }
}
