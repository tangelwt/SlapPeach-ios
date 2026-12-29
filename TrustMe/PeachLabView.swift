import AVFoundation
import SwiftUI
import WebKit

/// Bundled UI only. The lab never receives a user ID, token, profile or wallet.
struct PeachLabView: UIViewRepresentable {
    let features: [String]

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.add(context.coordinator, name: "peachAudio")
        let keys = ["drop", "badge", "plus"].filter { features.contains($0) }
        let zh = Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true
        let options = "features=" + keys.joined(separator: ",") + "&lang=" + (zh ? "zh" : "en")
        configuration.userContentController.addUserScript(WKUserScript(
            source: "window.peachLabOptions = '\(options)'", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.allowsLinkPreview = false
        guard !keys.isEmpty, let file = Bundle.main.url(forResource: "index", withExtension: "html",
                                                       subdirectory: "PeachLab") else {
            let label = UILabel()
            label.text = String(localized: "Preview unavailable")
            label.textAlignment = .center
            view.scrollView.backgroundColor = .systemBackground
            view.addSubview(label)
            label.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: view.centerYAnchor)
            ])
            return view
        }
        context.coordinator.entry = file
        view.loadFileURL(file, allowingReadAccessTo: file.deletingLastPathComponent())
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.discard()
        view.stopLoading()
        view.pauseAllMediaPlayback(completionHandler: nil)
        view.configuration.userContentController.removeScriptMessageHandler(forName: "peachAudio")
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var entry: URL?
        private let recorder = VoiceRecorder()
        private var activeTicket: Int?

        override init() {
            super.init()
            NotificationCenter.default.addObserver(self, selector: #selector(discard),
                name: UIApplication.didEnterBackgroundNotification, object: nil)
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let entry, action.targetFrame?.isMainFrame == true, action.request.url == entry else {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { discard() }

        @objc func discard() {
            activeTicket = nil
            recorder.discard()
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let entry, message.frameInfo.isMainFrame, let view = message.webView, view.url == entry,
                  let request = message.body as? [String: Any], let action = request["action"] as? String else { return }
            if action == "discard" { discard(); return }
            guard let ticket = request["ticket"] as? Int else { return }
            switch action {
            case "start":
                discard()
                activeTicket = ticket
                Task { [weak self, weak view] in
                    let granted = await AVAudioApplication.requestRecordPermission()
                    guard let self, let view, self.activeTicket == ticket else { return }
                    do {
                        guard granted, view.window != nil, view.url == entry else {
                            self.fail(view, ticket)
                            return
                        }
                        try self.recorder.start()
                        view.evaluateJavaScript("window.labAudio(\(ticket),'started')", completionHandler: nil)
                    } catch {
                        self.fail(view, ticket)
                    }
                }
            case "stop" where activeTicket == ticket:
                if recorder.isRecording { recorder.stop() }
                guard let file = recorder.fileURL, let data = try? Data(contentsOf: file),
                      !data.isEmpty, data.count <= 600_000 else {
                    fail(view, ticket)
                    return
                }
                discard()
                // Only a numeric ticket and a base64-encoded, local recording cross the bridge.
                view.evaluateJavaScript("window.labAudio(\(ticket),'done','\(data.base64EncodedString())')",
                                        completionHandler: nil)
            default: break
            }
        }

        private func fail(_ view: WKWebView, _ ticket: Int) {
            discard()
            view.evaluateJavaScript("window.labAudio(\(ticket),'error')", completionHandler: nil)
        }
    }
}
