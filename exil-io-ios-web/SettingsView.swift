import SwiftUI
import UIKit
import WebKit

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var showResetConfirm = false
    @State private var showCareerSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    group("GRAPHICS") {
                        label("Renderer")
                        Picker("Renderer", selection: $model.renderer) {
                            ForEach(RendererChoice.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        hint("Auto lets WebGPU run and falls back to WebGL when needed.")

                        Divider().overlay(Palette.line).padding(.vertical, 4)

                        label("Quality")
                        Picker("Quality", selection: $model.quality) {
                            ForEach(Quality.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        hint(model.quality.note)
                    }

                    group("GAME") {
                        label("Controls")
                        Picker("Controls", selection: $model.controls) {
                            ForEach(ControlsChoice.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        hint(model.controls.note)

                        Toggle("Smooth steering", isOn: $model.smoothing)
                            .tint(Palette.pink)
                        hint(model.smoothing ? "Softens small movements. Sharp turns stay instant." : "Follow every movement directly.")
                        if model.controls == .stick {
                            Toggle("Boost at the rim", isOn: $model.rimBoost)
                                .tint(Palette.pink)
                        }

                        Divider().overlay(Palette.line).padding(.vertical, 4)

                        Toggle(isOn: $model.hapticsEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Haptics").font(.system(size: 15, weight: .semibold))
                                Text("Taps for kills, levels and the end of a run").font(.system(size: 12.5)).foregroundStyle(Palette.dim)
                            }
                        }
                        .tint(Palette.pink)

                        Divider().overlay(Palette.line)

                        Toggle(isOn: $model.soundEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Sound").font(.system(size: 15, weight: .semibold))
                                Text("Eat, cut off and death sounds").font(.system(size: 12.5)).foregroundStyle(Palette.dim)
                            }
                        }
                        .tint(Palette.pink)

                        Divider().overlay(Palette.line)

                        Toggle(isOn: $model.keepAwake) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Keep the screen on").font(.system(size: 15, weight: .semibold))
                                Text("Stops the display from dimming in a run").font(.system(size: 12.5)).foregroundStyle(Palette.dim)
                            }
                        }
                        .tint(Palette.pink)
                    }

                    group("CAREER") {
                        Button { showCareerSettings = true } label: {
                            HStack(alignment: .center, spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Career & feedback")
                                        .font(.system(size: 15, weight: .semibold))
                                    Text("Level \(model.career.level) · \(model.career.rank) · effects, haptics and your career code")
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(Palette.dim)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(Palette.dim)
                            }
                            .foregroundStyle(Palette.text)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    group("SERVER") {
                        label("Game server")
                        TextField(AppModel.defaultBase, text: $model.serverBase)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 11)
                            .background(Palette.ground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Palette.line, lineWidth: 1))
                        HStack {
                            if model.serverBase != AppModel.defaultBase {
                                Button("Reset to crzx.space") { model.serverBase = AppModel.defaultBase }
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(Palette.orange)
                            }
                            Spacer()
                            Button("Check") { Task { await model.refreshStatus(); await model.refreshCareer() } }
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(Palette.dim)
                        }
                        hint(model.online.label)
                    }

                    group("YOUR RUNS") {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Best length \(model.bestLength)").font(.system(size: 15, weight: .semibold))
                                Text("\(model.games) runs · \(model.bestKills) kills")
                                    .font(.system(size: 12.5)).foregroundStyle(Palette.dim)
                            }
                            Spacer()
                            Button("Reset") { showResetConfirm = true }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Palette.orange)
                        }
                    }
                }
                .padding(18)
            }
            .background(ArenaBackground())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Palette.orange)
                }
            }
            .confirmationDialog("Reset your local best values?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { model.resetStats() }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showCareerSettings) { CareerSettingsView(model: model) }
        }
        .preferredColorScheme(.dark)
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(2)
                .foregroundStyle(Palette.dim)
            VStack(alignment: .leading, spacing: 10) { content() }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.panel, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Palette.line, lineWidth: 1))
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.text)
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(Palette.dim)
    }
}

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 12) {
                        GameMark(size: 64)
                        Text("exil-io")
                            .font(.system(size: 28, weight: .heavy, design: .rounded))
                            .foregroundStyle(Palette.ember)
                        Text("Version \(version)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.dim)
                    }
                    .padding(.top, 10)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("A slither.io-style arena: eat, grow and cut other snakes off. The world runs on the server at crzx.space, the same one the browser version uses — this app is the native way in.")
                            .font(.system(size: 14))
                            .foregroundStyle(Palette.text.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)

                        Text("The arena itself is the open-source web game (WebAssembly + WebGPU) shown full screen; the start screen, your saved stats and the settings around it are native.")
                            .font(.system(size: 13))
                            .foregroundStyle(Palette.dim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Link(destination: URL(string: "https://crzx.space/exil-io/")!) {
                        HStack {
                            Text("crzx.space/exil-io")
                                .font(.system(size: 14, weight: .semibold))
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundStyle(Palette.orange)
                        .padding(16)
                        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    Link(destination: URL(string: "https://github.com/CRZX1337/exil-io-web")!) {
                        HStack {
                            Text("Source (MIT)")
                                .font(.system(size: 14, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(Palette.dim)
                        .padding(16)
                        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(20)
            }
            .background(ArenaBackground())
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Palette.orange)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// Seven taps on the version line open this: the password goes straight to the page, which
/// sends its hash to the server. Wrong passwords are answered by the server, not here.
struct AdminLoginView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("The admin panel opens inside the game.")
                    .font(.system(size: 14))
                    .foregroundStyle(Palette.dim)
                SecureField("Server password", text: $password)
                    .textContentType(.password)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .font(.system(size: 16))
                    .padding(14)
                    .background(Palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Button {
                    let pw = password
                    password = ""
                    model.adminRequest = AppModel.AdminRequest(password: pw)
                    dismiss()
                } label: {
                    Text("Unlock")
                        .font(.system(size: 16, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Palette.ember, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.black)
                }
                .disabled(password.isEmpty)
                Spacer()
            }
            .padding(20)
            .background(ArenaBackground())
            .navigationTitle("Admin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}

/// The only new surface: the shared web settings page in a sheet. Every feedback switch
/// stays in the web page; this wrapper injects the career fields and forwards the bridge.
struct CareerSettingsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CareerSettingsWebView(model: model)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Career & feedback")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Palette.orange)
                    }
                }
        }
        .preferredColorScheme(.dark)
    }
}

private struct CareerSettingsWebView: UIViewRepresentable {
    let model: AppModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.userContentController.add(context.coordinator, name: "exil")

        let css = """
        (function(){const s=document.createElement('style');
        s.textContent='*{-webkit-touch-callout:none!important}';document.documentElement.appendChild(s);})();
        """
        config.userContentController.addUserScript(
            WKUserScript(source: css, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        var settings = model.gameSettings
        settings["name"] = model.effectiveName
        settings["skin"] = String(model.skinID)
        settings["app"] = "1"
        settings["settings"] = "1"
        if let data = try? JSONEncoder().encode(settings) {
            let source = "window.exilOffline = " + String(decoding: data, as: UTF8.self) + ";"
            config.userContentController.addUserScript(
                WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.isMultipleTouchEnabled = true
        web.scrollView.isScrollEnabled = true
        web.scrollView.bounces = true
        web.scrollView.contentInsetAdjustmentBehavior = .automatic
        web.scrollView.delaysContentTouches = false
        web.allowsBackForwardNavigationGestures = false
        web.isOpaque = true
        web.backgroundColor = UIColor(red: 0.04, green: 0.024, blue: 0.071, alpha: 1)
        if let url = Bundle.main.url(forResource: "offline", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            web.loadHTMLString("<html><body style='background:#0A0612;color:#F2EDF6;font:16px -apple-system;padding:32px'>The offline page is missing from this build.</body></html>", baseURL: nil)
        }
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.configuration.userContentController.removeScriptMessageHandler(forName: "exil")
        web.navigationDelegate = nil
        web.stopLoading()
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        private let model: AppModel
        init(model: AppModel) { self.model = model }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, message.name == "exil",
                  let body = message.body as? [String: Any],
                  let type = body["t"] as? String
            else { return }
            switch type {
            case "career": model.bridgeCareer(body)
            case "career-uuid":
                if let uuid = body["uuid"] as? String { model.bridgeCareerUUID(uuid) }
            case "career-settings":
                if let settings = body["settings"] as? [String: Any] { model.bridgeCareerSettings(settings) }
            case "haptic":
                model.bridgeHaptic(body["kind"] as? String ?? "ui")
            default: break
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.allow); return }
            let allowedHost = URL(string: model.serverBase)?.host
            if url.isFileURL || url.scheme == "about" || url.host == allowedHost || url.host == "crzx.space" {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            }
        }
    }
}
