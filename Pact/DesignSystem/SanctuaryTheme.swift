import SwiftUI

enum SanctuaryID: String, Codable, CaseIterable, Identifiable {
    case threshold, summit, stillwater, garden

    var id: String { rawValue }

    var theme: SanctuaryTheme {
        switch self {
        case .threshold: .threshold
        case .summit: .summit
        case .stillwater: .stillwater
        case .garden: .garden
        }
    }

    init(stored: String?) {
        self = SanctuaryID(rawValue: stored ?? "") ?? .threshold
    }
}

struct SanctuaryTheme: Equatable, Identifiable {
    let id: SanctuaryID
    let name: String
    let meaning: String
    let detail: String
    let artwork: String
    let background: Color
    let surface: Color
    let accent: Color
    let text: Color
    let muted: Color
    let border: Color
    let raised: Color
    let card: Color
    let onAccent: Color

    static func == (lhs: SanctuaryTheme, rhs: SanctuaryTheme) -> Bool { lhs.id == rhs.id }

    /// Sanctuary choices change the artwork while keeping the shared Pact palette.
    static let threshold = SanctuaryTheme(
        id: .threshold,
        name: "The Threshold",
        meaning: "New beginnings.",
        detail: "Every journey begins with a single step.",
        artwork: "Threshold",
        background: PactPalette.background,
        surface: PactPalette.surface,
        accent: PactPalette.amber,
        text: PactPalette.text,
        muted: PactPalette.muted,
        border: PactPalette.border,
        raised: Color(rgb: 0x2A241B),
        card: PactPalette.surface,
        onAccent: PactPalette.background)

    static let summit = SanctuaryTheme(
        id: .summit,
        name: "The Summit",
        meaning: "Strength and determination.",
        detail: "Keep climbing. Your future is worth it.",
        artwork: "Summit",
        background: PactPalette.background,
        surface: PactPalette.surface,
        accent: PactPalette.amber,
        text: PactPalette.text,
        muted: PactPalette.muted,
        border: PactPalette.border,
        raised: Color(rgb: 0x2A241B),
        card: PactPalette.surface,
        onAccent: PactPalette.background)

    static let stillwater = SanctuaryTheme(
        id: .stillwater,
        name: "Stillwater",
        meaning: "Peace and clarity.",
        detail: "Find strength in stillness.",
        artwork: "Stillwater",
        background: PactPalette.background,
        surface: PactPalette.surface,
        accent: PactPalette.amber,
        text: PactPalette.text,
        muted: PactPalette.muted,
        border: PactPalette.border,
        raised: Color(rgb: 0x2A241B),
        card: PactPalette.surface,
        onAccent: PactPalette.background)

    static let garden = SanctuaryTheme(
        id: .garden,
        name: "The Garden",
        meaning: "Growth and reflection.",
        detail: "Growth happens one day at a time.",
        artwork: "Garden",
        background: PactPalette.background,
        surface: PactPalette.surface,
        accent: PactPalette.amber,
        text: PactPalette.text,
        muted: PactPalette.muted,
        border: PactPalette.border,
        raised: Color(rgb: 0x2A241B),
        card: PactPalette.surface,
        onAccent: PactPalette.background)

    static var all: [SanctuaryTheme] { SanctuaryID.allCases.map(\.theme) }
}

@MainActor @Observable
final class AppearanceSettings {
    static let live = AppearanceSettings()
    private static let sanctuaryKey = "Pact.sanctuary"

    var reduceMotion: Bool {
        didSet { UserDefaults.standard.set(reduceMotion, forKey: "Pact.reduceMotion") }
    }

    var sanctuary: SanctuaryID {
        didSet { UserDefaults.standard.set(sanctuary.rawValue, forKey: Self.sanctuaryKey) }
    }

    var theme: SanctuaryTheme { sanctuary.theme }

    init() {
        reduceMotion = UserDefaults.standard.bool(forKey: "Pact.reduceMotion")
        sanctuary = SanctuaryID(stored: UserDefaults.standard.string(forKey: Self.sanctuaryKey))
    }
}
