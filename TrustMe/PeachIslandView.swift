import SwiftUI
import WebKit

private var chinese: Bool {
    Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true
}

struct IslandPreview: View {
    let town: TownCapability
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var release: MobileRelease
    @State private var document: String?
    @State private var islandScene: TownScene?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        ZStack {
            Color(hex: 0x99EEE0).ignoresSafeArea()
            if let document, let islandScene {
                IslandWebView(document: document, scene: islandScene) { self.document = nil; failed = true }
                    .ignoresSafeArea()
            } else if failed {
                VStack(spacing: 14) {
                    Text(verbatim: chinese ? "暂时无法登岛。" : "Couldn’t open the island.")
                    Button(chinese ? "重试" : "Try again") { attempt += 1 }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView(chinese ? "正在登岛…" : "Loading Peach Island…")
            }
        }
        .overlay(alignment: .topLeading) {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.body.bold()).foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44).background(.white.opacity(0.95), in: Circle())
            }
            .accessibilityLabel(chinese ? "关闭" : "Close")
            .padding(14)
        }
        .environment(\.colorScheme, .light)
        .task(id: attempt) {
            failed = false
            do {
                let scene = try await APIClient.shared.openIsland(town)
                let data = try JSONEncoder().encode(scene)
                guard let url = Bundle.main.url(forResource: "PeachIsland", withExtension: "html") else {
                    throw APIClientError.invalidResponse
                }
                let html = try String(contentsOf: url, encoding: .utf8)
                try Task.checkCancellation()
                // Only validated ASCII scene fields enter the bundled renderer.
                // The web view never sees cookies, the app session or an AI key.
                let lang = chinese ? "zh" : "en"
                let origin = try JSONEncoder().encode(APIConfig.baseURL.absoluteString)
                // Only base64-encoded, validated PNG data can enter the bundled script.
                let art = release.cachedIslandArt.map { "window.peachIslandArt='\($0)';" } ?? ""
                let boot = art + "window.peachLanguage='\(lang)';window.peachIslandScene=\(String(decoding: data, as: UTF8.self));" +
                    "window.peachIslandOrigin=\(String(decoding: origin, as: UTF8.self));"
                islandScene = scene
                document = html.replacingOccurrences(of: "<script>", with: "<script>" + boot)
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }
}

private struct IslandWebView: UIViewRepresentable {
    @Environment(\.scenePhase) private var phase
    let document: String
    let scene: TownScene
    let onFailure: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(scene, onFailure) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "island")
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        view.scrollView.isScrollEnabled = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.allowsLinkPreview = false
        view.isOpaque = false
        view.loadHTMLString(document, baseURL: nil)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        let background = phase == .background
        guard background != context.coordinator.background else { return }
        context.coordinator.background = background
        context.coordinator.syncVisibility(view)
    }

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.background = true
        coordinator.syncVisibility(view)
        view.configuration.userContentController.removeScriptMessageHandler(forName: "island", contentWorld: .page)
        view.navigationDelegate = nil
        view.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandlerWithReply {
        var background = false
        func syncVisibility(_ view: WKWebView) {
            let event = background ? "island-background" : "island-foreground"
            view.evaluateJavaScript("window.dispatchEvent(new Event('\(event)'))", completionHandler: nil)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if background { syncVisibility(webView) }
        }

        let scene: TownScene
        let onFailure: () -> Void
        init(_ scene: TownScene, _ onFailure: @escaping () -> Void) {
            self.scene = scene
            self.onFailure = onFailure
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage,
                                   replyHandler: @escaping (Any?, String?) -> Void) {
            guard message.frameInfo.isMainFrame, message.name == "island",
                  let body = message.body as? [String: Any], let action = body["action"] as? String,
                  let fields = body["fields"] as? [String: Any] else {
                replyHandler(nil, "Invalid island request")
                return
            }
            Task { @MainActor in
                do {
                    let result = try await APIClient.shared.islandAction(action, fields: fields, scene: scene)
                    replyHandler(result, nil)
                } catch {
                    replyHandler(nil, "Island unavailable")
                }
            }
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { onFailure() }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { onFailure() }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { onFailure() }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            let local = action.request.url == nil || action.request.url?.scheme == "about"
            decisionHandler(local && action.navigationType == .other ? .allow : .cancel)
        }
    }
}
