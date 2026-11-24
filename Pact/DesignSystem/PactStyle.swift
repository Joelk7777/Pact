import SwiftUI

/// The white Pact mark. Token balances use the coin, not this.
struct PactLogo: View {
    var size: CGFloat = 28

    var body: some View {
        Image("PactMark")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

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

/// Neutral metal used by the homepage controls. Sanctuary accents stay on theme-aware surfaces.
enum Platinum {
    static let background = Color(rgb: 0x080808)
    static let surface = Color(rgb: 0x141414)
    static let elevated = Color(rgb: 0x1C1C1C)
    static let text = Color(rgb: 0xF5F5F5)
    static let secondary = Color(rgb: 0x999999)
    static let accent = Color(rgb: 0xD9D9D9)
    static let line = Color(rgb: 0x2A2A2A)
    static let highlight = Color(rgb: 0xF5F5F5)
}

struct PanicChip: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .font(.subheadline.weight(.semibold))
                Text("Panic")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(Platinum.text)
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(Capsule().fill(Platinum.elevated))
            .overlay(Capsule().strokeBorder(Platinum.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Panic")
        .accessibilityHint("Opens coping exercises and support")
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
