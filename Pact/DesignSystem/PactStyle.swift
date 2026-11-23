import SwiftUI

enum Ink {
    @MainActor private static var theme: SanctuaryTheme { AppearanceSettings.live.theme }
    @MainActor static var night: Color { theme.background }
    @MainActor static var surface: Color { theme.surface }
    @MainActor static var raised: Color { theme.raised }
    @MainActor static var text: Color { theme.text }
    @MainActor static var muted: Color { theme.muted }
    /// Active Sanctuary accent. The name stays so every existing control follows the choice.
    @MainActor static var mint: Color { theme.accent }
    @MainActor static var card: Color { theme.card }
    @MainActor static var line: Color { theme.border }
    @MainActor static var stroke: Color { theme.accent }
    @MainActor static var onAccent: Color { theme.onAccent }
}

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct SectionCaption: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(.caption2.weight(.semibold)).tracking(2.2).foregroundStyle(Ink.muted)
    }
}

struct PactPanel<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.surface.gradient, in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.065)))
    }
}
