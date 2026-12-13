import SwiftUI
import UIKit
import WebKit

/// The game in a full-bleed WKWebView: the online arena from the server, or the bundled
/// offline build read from the app itself. All game chrome stays inside the page; the app
/// supplies the session settings before startup and listens for lifecycle events.
struct GameWebView: UIViewRepresentable {
    let session: GameSession
    @ObservedObject var model: AppModel
    @Binding var reloadToken: Int

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.userContentController.add(context.coordinator, name: "exil")
        // no long-press callouts over the arena: nothing there can be copied anyway
        let css = """
        (function(){const s=document.createElement('style');
        s.textContent='*{-webkit-touch-callout:none!important}';document.documentElement.appendChild(s);})();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: css, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        if session.isOffline {
            var settings = model.gameSettings
            settings["name"] = session.name
            settings["skin"] = String(session.skin)
            settings["app"] = "1"
            if let data = try? JSONEncoder().encode(settings) {
                let source = "window.exilOffline = " + String(decoding: data, as: UTF8.self) + ";"
                config.userContentController.addUserScript(
                    WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
            }
        }

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.isMultipleTouchEnabled = true
        web.scrollView.delaysContentTouches = false
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false
        web.isOpaque = true
        web.backgroundColor = UIColor(red: 0.04, green: 0.024, blue: 0.071, alpha: 1)
        context.coordinator.loadedToken = reloadToken
        load(session, in: web)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        if context.coordinator.loadedToken != reloadToken {
            context.coordinator.loadedToken = reloadToken
            load(session, in: web)
        }
        // a password from the native admin prompt: the page does the hashing and the auth
        if let req = model.adminRequest, req.id != context.coordinator.lastAdmin {
            context.coordinator.lastAdmin = req.id
            if let data = try? JSONEncoder().encode(req.password), let js = String(data: data, encoding: .utf8) {
                web.evaluateJavaScript("(window.__exilAdmin && window.__exilAdmin.unlock(\(js)), !!window.__exilAdmin)") { ok, _ in
                    if !(ok as? Bool ?? false) {
                        DispatchQueue.main.async {
                            model.adminNote = "Admin works in the online arena. The offline game has no server to administer."
                        }
                    }
                }
            }
        }
    }

    private func load(_ session: GameSession, in web: WKWebView) {
        if session.isOffline {
            // file:// needs the folder it may read (the page is a single file, but WebKit insists)
            web.loadFileURL(session.url, allowingReadAccessTo: session.url.deletingLastPathComponent())
        } else {
            web.load(URLRequest(url: session.url))
        }
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "exil")
        web.navigationDelegate = nil
        web.stopLoading()
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        private let model: AppModel
        var loadedToken = 0
        var lastAdmin: UUID?

        init(model: AppModel) {
            self.model = model
        }

        // MARK: bridge

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, message.name == "exil",
                  let body = message.body as? [String: Any],
                  let type = body["t"] as? String
            else { return }

            switch type {
            case "ready":
                model.bridgeReady()
            case "hello":
                model.bridgeHello(players: body["players"] as? Int ?? 0)
            case "net":
                model.bridgeNet(body["text"] as? String ?? "", isProblem: (body["cls"] as? String) == "bad")
            case "death":
                model.bridgeDeath(length: body["len"] as? Int ?? 0,
                                  kills: body["kills"] as? Int ?? 0,
                                  best: body["best"] as? Int ?? 0)
            case "career":
                model.bridgeCareer(body)
            case "career-uuid":
                if let uuid = body["uuid"] as? String { model.bridgeCareerUUID(uuid) }
            case "career-settings":
                if let settings = body["settings"] as? [String: Any] { model.bridgeCareerSettings(settings) }
            case "haptic":
                model.bridgeHaptic(body["kind"] as? String ?? "ui")
            case "full":
                model.bridgeFull()
            case "gpu-fallback":
                model.bridgeGPUFallback()
            case "home":
                model.endGame()
            case "started":
                model.bridgeStarted()
            default:
                break
            }
        }

        // MARK: navigation

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            model.bridgeError("The game stopped. Please start a new run.")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            let ns = error as NSError
            if ns.code == NSURLErrorCancelled { return }   // leaving the game is not a failure
            model.bridgeError("The game could not be loaded.")
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.allow); return }
            if url.isFileURL || url.scheme == "about" || url.host == model.session?.url.host {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            }
        }
    }
}
