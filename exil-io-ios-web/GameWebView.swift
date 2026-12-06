import SwiftUI
import WebKit

/// The web game in a full-bleed WKWebView. All game chrome stays inside the page;
/// the app only listens to its bridge messages.
struct GameWebView: UIViewRepresentable {
    let url: URL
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

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false
        web.isOpaque = true
        web.backgroundColor = UIColor(red: 0.04, green: 0.024, blue: 0.071, alpha: 1)
        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        if context.coordinator.loadedToken != reloadToken {
            context.coordinator.loadedToken = reloadToken
            web.load(URLRequest(url: url))
        }
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        private let model: AppModel
        var loadedToken = 0

        init(model: AppModel) {
            self.model = model
        }

        // MARK: bridge

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.name == "exil",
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
            case "full":
                model.bridgeFull()
            case "gpu-fallback":
                model.bridgeGPUFallback()
            default:
                break
            }
        }

        // MARK: navigation

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            model.bridgeError("The game page could not be loaded. Check your connection.")
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.allow); return }
            if url.scheme == "about" || url.isFileURL || url.host == webView.url?.host {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            }
        }
    }
}
