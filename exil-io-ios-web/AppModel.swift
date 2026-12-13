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

/// The small career summary the native Home shows in the run summary row.
struct CareerSummary: Equatable {
    var level: Int
    var rank: String
    var xp: Int
    var xpInto: Int
    var xpToNext: Int
    var pending: Int

    static let empty = CareerSummary(level: 1, rank: "Drifter", xp: 0, xpInto: 0, xpToNext: 100, pending: 0)

    var isMax: Bool { xpToNext <= 0 }
    var progress: Double { isMax ? 1 : max(0, min(1, Double(xpInto) / Double(max(1, xpToNext)))) }
    var barText: String { isMax ? "MAX" : "\(xpInto.formatted()) / \(xpToNext.formatted()) XP" }
}

private struct CareerResponse: Decodable {
    let xp: Int
    let level: Int
    let rank: String
    let xpInto: Int?
    let xpToNext: Int?
    let pending: Int?
}

private struct CareerEnvelope: Decodable { let career: CareerResponse }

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
        static let careerUuid = "exil.careerUuid.app"
        static let careerSettings = "exil.careerSettings.app"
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
    @Published var hapticsEnabled: Bool { didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics); updateCareerHaptics(hapticsEnabled) } }
    @Published var keepAwake: Bool { didSet { defaults.set(keepAwake, forKey: Keys.keepAwake) } }
    @Published var soundEnabled: Bool { didSet { defaults.set(soundEnabled, forKey: Keys.sound) } }
    @Published var serverBase: String { didSet { defaults.set(serverBase, forKey: Keys.base); online = .unknown } }

    /// Stable for this install; only an import from another device changes it.
    @Published private(set) var careerUuid: String
    /// JSON string shared with both web pages: shake/flash/hitstop/slowmo/haptics/effects/ui/reduceMotion.
    @Published var careerSettings: String { didSet { defaults.set(careerSettings, forKey: Keys.careerSettings) } }
    @Published private(set) var career = CareerSummary.empty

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
        let haptics = d.object(forKey: Keys.haptics) == nil ? true : d.bool(forKey: Keys.haptics)
        hapticsEnabled = haptics
        keepAwake = d.object(forKey: Keys.keepAwake) == nil ? true : d.bool(forKey: Keys.keepAwake)
        soundEnabled = d.object(forKey: Keys.sound) as? Bool ?? true
        serverBase = d.string(forKey: Keys.base) ?? Self.defaultBase
        let storedUuid = (d.string(forKey: Keys.careerUuid) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let uuid = UUID(uuidString: storedUuid) != nil ? storedUuid.lowercased() : UUID().uuidString.lowercased()
        careerUuid = uuid
        d.set(uuid, forKey: Keys.careerUuid)
        var feedback = Self.feedbackDefaults
        if let raw = d.string(forKey: Keys.careerSettings),
           let data = raw.data(using: .utf8),
           let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            feedback.merge(saved) { _, new in new }
        }
        feedback["haptics"] = haptics
        let settingsJSON = Self.feedbackJSON(feedback)
        careerSettings = settingsJSON
        d.set(settingsJSON, forKey: Keys.careerSettings)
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

    var careerApi: String { serverBase }

    /// Loads the same career the web pages use. On a new install this creates it at level 1.
    func refreshCareer() async {
        guard let url = URL(string: Self.careerLoadURL(for: serverBase)) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 6
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["uuid": careerUuid, "create": true])
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
            let decoder = JSONDecoder()
            let c: CareerResponse
            if let direct = try? decoder.decode(CareerResponse.self, from: data) {
                c = direct
            } else {
                c = try decoder.decode(CareerEnvelope.self, from: data).career
            }
            career = CareerSummary(level: c.level, rank: c.rank, xp: c.xp,
                                   xpInto: c.xpInto ?? 0,
                                   xpToNext: c.xpToNext ?? (c.level >= 50 ? 0 : 100),
                                   pending: c.pending ?? career.pending)
        } catch {
            // The Home keeps the last known summary; the game page still syncs offline.
        }
    }

    private static func careerLoadURL(for base: String) -> String {
        var b = base.trimmingCharacters(in: .whitespacesAndNewlines)
        if b.isEmpty { b = defaultBase }
        if !b.hasSuffix("/") { b += "/" }
        return b + "api/career/load"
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
         "sound": soundEnabled ? "1" : "0",
         "careerUuid": careerUuid, "careerApi": careerApi, "careerSettings": careerSettings]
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
    }

    func bridgeCareer(_ body: [String: Any]) {
        let level = intValue(body["level"]) ?? career.level
        let rank = body["rank"] as? String ?? career.rank
        let xp = intValue(body["xp"]) ?? career.xp
        let into = intValue(body["xpInto"]) ?? career.xpInto
        let next = intValue(body["xpToNext"]) ?? career.xpToNext
        let pending = intValue(body["pending"]) ?? 0
        career = CareerSummary(level: level, rank: rank, xp: xp, xpInto: into, xpToNext: next, pending: pending)
    }

    func bridgeCareerUUID(_ raw: String) {
        let uuid = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard UUID(uuidString: uuid) != nil, uuid != careerUuid else { return }
        careerUuid = uuid
        defaults.set(uuid, forKey: Keys.careerUuid)
        career = .empty
        Task { await refreshCareer() }
    }

    func bridgeCareerSettings(_ values: [String: Any]) {
        var feedback = Self.feedbackDict(careerSettings)
        for key in ["shake", "flash", "hitstop", "slowmo", "effects", "ui", "reduceMotion"] {
            if let value = values[key] { feedback[key] = value }
        }
        if let haptics = values["haptics"] as? Bool { hapticsEnabled = haptics }
        feedback["haptics"] = hapticsEnabled
        careerSettings = Self.feedbackJSON(feedback)
    }

    func bridgeHaptic(_ kind: String) {
        guard hapticsEnabled else { return }
        let style: UIImpactFeedbackGenerator.FeedbackStyle
        switch kind {
        case "death": style = .soft
        case "level": style = .medium
        case "ui": style = .light
        default: style = .medium
        }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func intValue(_ value: Any?) -> Int? {
        if let n = value as? Int { return n }
        if let n = value as? NSNumber { return n.intValue }
        if let s = value as? String { return Int(s) }
        return nil
    }

    private func updateCareerHaptics(_ on: Bool) {
        var feedback = Self.feedbackDict(careerSettings)
        guard (feedback["haptics"] as? Bool) != on else { return }
        feedback["haptics"] = on
        careerSettings = Self.feedbackJSON(feedback)
    }

    private static let feedbackDefaults: [String: Any] = [
        "shake": true, "flash": true, "hitstop": true, "slowmo": true,
        "haptics": true, "effects": 1.0, "ui": 1.0, "reduceMotion": false,
    ]

    private static func feedbackDict(_ raw: String) -> [String: Any] {
        var values = feedbackDefaults
        if let data = raw.data(using: .utf8),
           let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            values.merge(saved) { _, new in new }
        }
        return values
    }

    private static func feedbackJSON(_ values: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: values, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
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
