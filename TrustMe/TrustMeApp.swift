import SwiftUI
import UIKit

@main
struct TrustMeApp: App {
    @StateObject private var session = SessionStore()

    init() {
        // Let Form/List screens show the teal jelly background instead
        // of the default white grouped background.
        UITableView.appearance().backgroundColor = .clear
        UICollectionView.appearance().backgroundColor = .clear
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .tint(Theme.accent)
        }
    }
}
