import SwiftUI
import UIKit
import WebKit

/// The game in a full-bleed WKWebView: the online arena from the server, or the bundled
/// offline build read from the app itself. All game chrome stays inside the page; the app
/// only pre-fills name/skin and listens to the bridge.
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
            let bootstrap = Self.offlineBootstrap(name: session.name, skin: session.skin)
            config.userContentController.addUserScript(
                WKUserScript(source: bootstrap, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false
        web.isOpaque = true
        web.backgroundColor = UIColor(red: 0.04, green: 0.024, blue: 0.071, alpha: 1)
        load(session, in: web)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        if context.coordinator.loadedToken != reloadToken {
            context.coordinator.loadedToken = reloadToken
            load(session, in: web)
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

    /// The offline page is the standalone game: it has its own start screen, so the app fills in
    /// the nickname and skin, presses PLAY as soon as the page is ready, hides the links that only
    /// make sense in a browser, and reports the end of a run back (haptics, best values).
    static func offlineBootstrap(name: String, skin: Int) -> String {
        let encoded = (try? JSONSerialization.data(withJSONObject: [name])) ?? Data("[\"Player\"]".utf8)
        let jsArray = String(data: encoded, encoding: .utf8) ?? "[\"Player\"]"
        let jsName = String(jsArray.dropFirst().dropLast())
        return """
        (function () {
          var NAME = \(jsName), SKIN = \(skin);
          var post = function (m) {
            try { window.webkit.messageHandlers.exil.postMessage(m); } catch (e) {}
          };
          var style = document.createElement('style');
          style.textContent = '#dl, #toOnline, #tech { display: none !important; }';
          (document.head || document.documentElement).appendChild(style);
          post({ t: 'ready' });

          // The page shows its own WebGPU troubleshooting card when the adapter is missing
          // (the simulator has no GPU). An app has nobody to read it: take the WebGL button.
          var gpuFixed = false;
          new MutationObserver(function () {
            if (gpuFixed) return;
            var gl = document.querySelector('[data-a="gl"]');
            if (gl) { gpuFixed = true; gl.click(); }
          }).observe(document.body, { childList: true, subtree: true });

          var tries = 0;
          function boot() {
            var play = document.getElementById('play');
            if (!play || !play.onclick) { if (++tries < 300) return setTimeout(boot, 100); return; }
            var input = document.getElementById('name');
            if (input) input.value = NAME;
            var swatches = document.querySelectorAll('#skins .skin');
            if (swatches[SKIN]) swatches[SKIN].click();
            var over = document.getElementById('over');
            var running = document.body.classList.contains('playing');
            watchDeath();                 // observe before pressing: the class flips inside the click
            if (!running && (!over || over.classList.contains('hidden'))) play.click();
            // the observer only sees changes, and the first start happened just now
            if (document.body.classList.contains('playing')) post({ t: 'started' });
          }
          function watchDeath() {
            var seen = false, announced = false;
            new MutationObserver(function () {
              if (!announced && document.body.classList.contains('playing')) {
                announced = true; post({ t: 'started' });
              }
              var over = document.getElementById('over');
              if (!over) return;
              if (!over.classList.contains('hidden') && !seen) {
                seen = true;
                post({ t: 'death',
                       len: parseInt(document.getElementById('oLen').textContent, 10) || 0,
                       kills: parseInt(document.getElementById('oKills').textContent, 10) || 0,
                       best: parseInt(document.getElementById('oBest').textContent, 10) || 0 });
                setTimeout(function () { seen = false; }, 800);   // PLAY AGAIN hides it again
              }
            }).observe(document.body, { attributes: true, subtree: true, attributeFilter: ['class'] });
          }
          boot();
        })();
        """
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
            case "started":
                model.bridgeStarted()
            default:
                break
            }
        }

        // MARK: navigation

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            let ns = error as NSError
            if ns.code == NSURLErrorCancelled { return }   // leaving the game is not a failure
            model.bridgeError("The game could not be loaded.")
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.allow); return }
            if url.isFileURL || url.scheme == "about" || url.host == webView.url?.host {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            }
        }
    }
}
