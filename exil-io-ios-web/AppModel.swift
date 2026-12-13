import Foundation
import SwiftUI
import UIKit

enum Quality: String, CaseIterable, Identifiable {
    case sharp, balanced, fast
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sharp: return "Sharp"
        case .balanced: return "Balanced"
        case .fast: return "Fast"
        }
    }
    var note: String {
        switch self {
        case .sharp: return "Full resolution — best on recent iPhones"
        case .balanced: return "Slightly softer, cooler and smoother"
        case .fast: return "Lowest resolution, longest battery life"
        }
    }
}

enum ControlsChoice: String, CaseIterable, Identifiable {
    case drag, stick
    var id: String { rawValue }
    var title: String {
        switch self {
        case .drag: return "Drag"
        case .stick: return "Joystick"
        }
    }
    var note: String {
        switch self {
        case .drag: return "Steer toward your finger — the snake follows it around the screen."
        case .stick: return "Move your thumb to steer. Hold a second finger to boost."
        }
    }
}

enum RendererChoice: String, CaseIterable, Identifiable {
    case auto, webgpu, webgl
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return "Auto"
        case .webgpu: return "WebGPU"
        case .webgl: return "WebGL"
        }
    }
}

enum ServerState: Equatable {
    case unknown
    case offline
    case ready(players: Int)

    var label: String {
        switch self {
        case .unknown: return "Checking the server…"
        case .offline: return "Server unreachable"
        case .ready(let players):
            return players == 1 ? "Online · 1 player" : "Online · \(players) players"
        }
    }

    var isReady: Bool { if case .ready = self { return true }; return false }
}

enum GameKind: Equatable {
    case online
    case offline
}

struct GameSession: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let kind: GameKind
    let name: String
    let skin: Int

    var isOffline: Bool { kind == .offline }
}

@MainActor
final class AppModel: ObservableObject {
    private enum Keys {
        static let name = "exil.name"
        static let skin = "exil.skin"
        static let quality = "exil.quality"
        static let renderer = "exil.renderer"
        static let controls = "exil.controls"
        static let smoothing = "exil.smoothing"
        static let rimBoost = "exil.rimBoost"
        static let haptics = "exil.haptics"
        static let keepAwake = "exil.keepAwake"
        static let sound = "exil.sound.app"
        static let base = "exil.serverBase"
        static let best = "exil.best.app"
        static let bestKills = "exil.bestKills.app"
        static let games = "exil.games.app"
    }

    static let defaultBase = "https://crzx.space/exil-io/"

    private let defaults = UserDefaults.standard

    @Published var playerName: String { didSet { defaults.set(playerName, forKey: Keys.name) } }
    @Published var skinID: Int { didSet { defaults.set(skinID, forKey: Keys.skin) } }
    @Published var quality: Quality { didSet { defaults.set(quality.rawValue, forKey: Keys.quality) } }
    @Published var renderer: RendererChoice { didSet { defaults.set(renderer.rawValue, forKey: Keys.renderer) } }
    @Published var smoothing: Bool { didSet { defaults.set(smoothing, forKey: Keys.smoothing) } }
    @Published var rimBoost: Bool { didSet { defaults.set(rimBoost, forKey: Keys.rimBoost) } }
    @Published var controls: ControlsChoice { didSet { defaults.set(controls.rawValue, forKey: Keys.controls) } }
    @Published var hapticsEnabled: Bool { didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics) } }
    @Published var keepAwake: Bool { didSet { defaults.set(keepAwake, forKey: Keys.keepAwake) } }
    @Published var soundEnabled: Bool { didSet { defaults.set(soundEnabled, forKey: Keys.sound) } }
    @Published var serverBase: String { didSet { defaults.set(serverBase, forKey: Keys.base); online = .unknown } }

    @Published private(set) var bestLength: Int
    @Published private(set) var bestKills: Int
    @Published private(set) var games: Int

    @Published private(set) var online: ServerState = .unknown
    @Published private(set) var session: GameSession?

    // live state of the running game, fed by the page over the bridge
    /// A password typed in the native admin prompt, handed to the page once. The page sends
    /// it (as its sha256) to the server; the app never stores it.
    struct AdminRequest: Equatable { let id = UUID(); let password: String }
    @Published var adminRequest: AdminRequest? = nil
    @Published var adminNote: String? = nil   // the page could not open the panel (offline game)

    @Published var gameReady = false
    @Published var gameError: String?
    @Published var playersInGame = 0

    init() {
        let d = UserDefaults.standard
        playerName = d.string(forKey: Keys.name) ?? ""
        skinID = d.object(forKey: Keys.skin) == nil ? 0 : d.integer(forKey: Keys.skin)
        quality = Quality(rawValue: d.string(forKey: Keys.quality) ?? "") ?? .balanced
        renderer = RendererChoice(rawValue: d.string(forKey: Keys.renderer) ?? "") ?? .auto
        smoothing = d.object(forKey: Keys.smoothing) as? Bool ?? true
        rimBoost = d.object(forKey: Keys.rimBoost) as? Bool ?? true
        controls = ControlsChoice(rawValue: d.string(forKey: Keys.controls) ?? "") ?? .drag
        hapticsEnabled = d.object(forKey: Keys.haptics) == nil ? true : d.bool(forKey: Keys.haptics)
        keepAwake = d.object(forKey: Keys.keepAwake) == nil ? true : d.bool(forKey: Keys.keepAwake)
        soundEnabled = d.object(forKey: Keys.sound) as? Bool ?? true
        serverBase = d.string(forKey: Keys.base) ?? Self.defaultBase
        bestLength = d.integer(forKey: Keys.best)
        bestKills = d.integer(forKey: Keys.bestKills)
        games = d.integer(forKey: Keys.games)
    }

    var effectiveName: String {
        let trimmed = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Player" : String(trimmed.prefix(16))
    }

    var currentSkin: Skin { Skin.byID(skinID) }

    // MARK: - server

    func refreshStatus() async {
        guard let url = URL(string: Self.statusURL(for: serverBase)) else { online = .offline; return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 6
        request.cachePolicy = .reloadIgnoringLocalCacheData
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let players = json["players"] as? Int
            else { online = .offline; return }
            online = .ready(players: players)
        } catch {
            online = .offline
        }
    }

    private static func statusURL(for base: String) -> String {
        var b = base.trimmingCharacters(in: .whitespacesAndNewlines)
        if b.isEmpty { b = defaultBase }
        if !b.hasSuffix("/") { b += "/" }
        return b + "status"
    }

    // MARK: - session

    func startGame() {
        guard let url = gameURL() else { gameError = "That server address is not valid"; return }
        gameReady = false
        gameError = nil
        playersInGame = 0
        session = GameSession(url: url, kind: .online, name: effectiveName, skin: skinID)
        if keepAwake { UIApplication.shared.isIdleTimerDisabled = true }
    }

    /// The bundled offline build: the same game with the simulation running on the device,
    /// 60 computer snakes, no network. Settings are injected before the page loads.
    func startOffline() {
        guard let url = Bundle.main.url(forResource: "offline", withExtension: "html") else {
            gameError = "The offline game is missing from this build."
            return
        }
        gameError = nil
        playersInGame = 0
        gameReady = false                      // the page reports "started" once the run is on
        session = GameSession(url: url, kind: .offline, name: effectiveName, skin: skinID)
        if keepAwake { UIApplication.shared.isIdleTimerDisabled = true }
    }

    func endGame() {
        session = nil
        gameReady = false
        gameError = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    var gameSettings: [String: String] {
        ["quality": quality.rawValue, "renderer": renderer.rawValue, "control": controls.rawValue,
         "response": smoothing ? "smooth" : "direct", "rim": rimBoost ? "1" : "0",
         "sound": soundEnabled ? "1" : "0"]
    }

    func gameURL() -> URL? {
        var base = serverBase.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = Self.defaultBase }
        guard var comps = URLComponents(string: base), comps.scheme != nil, comps.host != nil else { return nil }
        var settings = gameSettings
        settings["name"] = effectiveName
        settings["skin"] = String(skinID)
        settings["app"] = "1"
        settings["home"] = "1"
        let existing = (comps.queryItems ?? []).filter { settings[$0.name] == nil }
        comps.queryItems = existing + settings.keys.sorted().map { URLQueryItem(name: $0, value: settings[$0]) }
        comps.percentEncodedQuery = comps.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return comps.url
    }

    // MARK: - bridge from the page

    func bridgeReady() { /* the page booted; the join follows with "hello" */ }

    func bridgeHello(players: Int) {
        playersInGame = players
        gameError = nil
        gameReady = true
        online = .ready(players: players)
    }

    func bridgeNet(_ text: String, isProblem: Bool) {
        if isProblem, gameReady == false, text.lowercased().contains("retrying") {
            gameError = "Can't reach the server. Check your connection and try again."
        }
    }

    func bridgeFull() { gameError = "The server is full right now. Try again in a moment." }

    /// The offline page reports this when its own start screen handed over to the run, so the app
    /// knows the simulation is really on (a black WebView alone proves nothing).
    func bridgeStarted() {
        gameReady = true
        gameError = nil
    }

    func bridgeGPUFallback() { /* the page switched to WebGL on its own; nothing to do */ }

    func bridgeDeath(length: Int, kills: Int, best: Int) {
        games += 1
        bestLength = max(bestLength, max(best, length))
        bestKills = max(bestKills, kills)
        defaults.set(bestLength, forKey: Keys.best)
        defaults.set(bestKills, forKey: Keys.bestKills)
        defaults.set(games, forKey: Keys.games)
        if hapticsEnabled {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    func bridgeError(_ message: String) { gameError = message }

    func resetStats() {
        bestLength = 0
        bestKills = 0
        games = 0
        defaults.set(0, forKey: Keys.best)
        defaults.set(0, forKey: Keys.bestKills)
        defaults.set(0, forKey: Keys.games)
    }
}
