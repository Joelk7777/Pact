import SwiftUI
import UIKit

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

    var uiAccent: UIColor { UIColor(accent) }
    var uiCard: UIColor { UIColor(card) }

    static func == (lhs: SanctuaryTheme, rhs: SanctuaryTheme) -> Bool { lhs.id == rhs.id }

    /// Default visual direction: Midnight Platinum. Other sanctuaries keep their own accents.
    static let threshold = SanctuaryTheme(
        id: .threshold,
        name: "The Threshold",
        meaning: "New beginnings.",
        detail: "Every journey begins with a single step.",
        artwork: "Threshold",
        background: Color(rgb: 0x080808),
        surface: Color(rgb: 0x121212),
        accent: Color(rgb: 0xC8CCD0),
        text: Color(rgb: 0xF5F5F5),
        muted: Color(rgb: 0xA3A3A3),
        border: Color(rgb: 0x292929),
        raised: Color(rgb: 0x1C1C1E),
        card: Color(rgb: 0x121212),
        onAccent: Color(rgb: 0x080808))

    static let summit = SanctuaryTheme(
        id: .summit,
        name: "The Summit",
        meaning: "Strength and determination.",
        detail: "Keep climbing. Your future is worth it.",
        artwork: "Summit",
        background: Color(rgb: 0x0D0C0A),
        surface: Color(rgb: 0x24201B),
        accent: Color(rgb: 0xD5AC78),
        text: Color(rgb: 0xF6F1E8),
        muted: Color(rgb: 0xB3A48F),
        border: Color(rgb: 0x3E372E),
        raised: Color(rgb: 0x3A342C),
        card: Color(rgb: 0x1C1915),
        onAccent: Color(rgb: 0x0D0C0A))

    static let stillwater = SanctuaryTheme(
        id: .stillwater,
        name: "Stillwater",
        meaning: "Peace and clarity.",
        detail: "Find strength in stillness.",
        artwork: "Stillwater",
        background: Color(rgb: 0x090D12),
        surface: Color(rgb: 0x19232B),
        accent: Color(rgb: 0xA9C7DE),
        text: Color(rgb: 0xF0F3F6),
        muted: Color(rgb: 0xA8B7C4),
        border: Color(rgb: 0x31414D),
        raised: Color(rgb: 0x2A3844),
        card: Color(rgb: 0x121A22),
        onAccent: Color(rgb: 0x090D12))

    static let garden = SanctuaryTheme(
        id: .garden,
        name: "The Garden",
        meaning: "Growth and reflection.",
        detail: "Growth happens one day at a time.",
        artwork: "Garden",
        background: Color(rgb: 0x0D0B10),
        surface: Color(rgb: 0x241F29),
        accent: Color(rgb: 0xC5AFD9),
        text: Color(rgb: 0xF4F0F6),
        muted: Color(rgb: 0xB6A9C0),
        border: Color(rgb: 0x3C3444),
        raised: Color(rgb: 0x352E3C),
        card: Color(rgb: 0x1A1620),
        onAccent: Color(rgb: 0x0D0B10))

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
