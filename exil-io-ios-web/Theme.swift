import SwiftUI

/// The game's palette, taken from the web client so the app and the arena look like one product.
enum Palette {
    static let ground = Color(hex: 0x0A0612)
    static let groundDeep = Color(hex: 0x06040C)
    static let pink = Color(hex: 0xFF3D81)
    static let orange = Color(hex: 0xFF8A3D)
    static let gold = Color(hex: 0xFFD166)
    static let text = Color(hex: 0xF2EDF6)
    static let dim = Color(hex: 0x8B8398)
    static let line = Color.white.opacity(0.10)
    static let panel = Color(hex: 0x140C1E).opacity(0.92)

    static let ember = LinearGradient(colors: [pink, orange],
                                      startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

/// One of the twelve preset skins (same stripe pairs as the web client).
struct Skin: Identifiable, Hashable {
    let id: Int
    let name: String
    let a: Color
    let b: Color

    static let all: [Skin] = [
        Skin(id: 0, name: "Jade", a: Color(hex: 0x34D399), b: Color(hex: 0x059669)),
        Skin(id: 1, name: "Sky", a: Color(hex: 0x38BDF8), b: Color(hex: 0x0369A1)),
        Skin(id: 2, name: "Violet", a: Color(hex: 0xA78BFA), b: Color(hex: 0x6D28D9)),
        Skin(id: 3, name: "Rose", a: Color(hex: 0xF472B6), b: Color(hex: 0xBE185D)),
        Skin(id: 4, name: "Amber", a: Color(hex: 0xFBBF24), b: Color(hex: 0xB45309)),
        Skin(id: 5, name: "Coral", a: Color(hex: 0xFB7185), b: Color(hex: 0xBE123C)),
        Skin(id: 6, name: "Lime", a: Color(hex: 0xA3E635), b: Color(hex: 0x4D7C0F)),
        Skin(id: 7, name: "Cyan", a: Color(hex: 0x22D3EE), b: Color(hex: 0x0E7490)),
        Skin(id: 8, name: "Ember", a: Color(hex: 0xFB923C), b: Color(hex: 0xC2410C)),
        Skin(id: 9, name: "Indigo", a: Color(hex: 0x818CF8), b: Color(hex: 0x4338CA)),
        Skin(id: 10, name: "Silver", a: Color(hex: 0xF1F5F9), b: Color(hex: 0x64748B)),
        Skin(id: 11, name: "Night", a: Color(hex: 0xFACC15), b: Color(hex: 0x27272A)),
    ]

    /// The diagonal stripes the web client paints on its skin buttons.
    var stripes: LinearGradient {
        LinearGradient(colors: [a, a, b, b],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func byID(_ id: Int) -> Skin {
        all.first { $0.id == id } ?? all[0]
    }
}

enum Names {
    /// The computer snakes' names: a random one is a good nickname when the field is empty.
    static let random: [String] = [
        "Noodle", "Slinky", "Viper", "Kaa", "Mamba", "Wiggles", "Nagini", "Zigzag", "Sir Hiss",
        "Boop", "Cobra Kai", "Pythonista", "Rattler", "Sidewinder", "Jormungandr", "Ouroboros",
        "Danger Noodle", "Spaghetti", "Slithers", "Taipan", "Adder", "Asp", "Basilisk", "Garter",
        "Krait", "Anaconda", "Boa", "Copperhead", "Hognose", "Kingsnake", "Milk Snake", "Racer",
        "Whip", "Coral", "Sssam", "Hisssy", "Zero Cool", "Lil Fang", "Mr. Scales", "Big Tony",
        "Worm", "Longboi", "Snek", "Nope Rope", "Sneaky", "Wriggle", "Laces", "Ziggy", "Pretzel",
        "Hissy Fit", "Captain Coil", "Medusa", "Twister", "Slurp", "Wyrm", "Sssteve", "Fangs Out",
        "Noodle Doodle", "Scaley Dan", "Velvet Viper", "Zap",
    ]

    static func randomName() -> String { random.randomElement() ?? "Noodle" }
}
