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

enum PactPalette {
    static let background = Color(rgb: 0x0A0A08)
    static let surface = Color(rgb: 0x201D18)
    static let border = Color(rgb: 0x433A2D)
    static let text = Color(rgb: 0xF8F4ED)
    static let muted = Color(rgb: 0xCBC1B1)
    static let amber = Color(rgb: 0xE3BD86)
    static let ivory = Color(rgb: 0xFFE7BE)
}

struct PactAtmosphere: View {
    var body: some View {
        PactPalette.background.overlay(alignment: .top) {
            RadialGradient(colors: [Color(rgb: 0x392819).opacity(0.55), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

struct PanicChip: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color(rgb: 0xAB302D), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Panic")
        .accessibilityHint("Opens a guided breathing exercise")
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

/// Shared segmented selector with full-size, individually accessible targets.
struct PactSegments: View {
    var title: String
    @Binding var selection: Bool
    var first: String
    var second: String
    var body: some View {
        HStack(spacing: 4) {
            segment(first, value: false)
            segment(second, value: true)
        }
        .padding(4)
        .background(Ink.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityIdentifier(title + "Tabs")
    }
    private func segment(_ label: String, value: Bool) -> some View {
        Button { selection = value } label: {
            Text(label).font(.subheadline.weight(.semibold))
                .foregroundStyle(selection == value ? Ink.night : Ink.muted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selection == value ? Ink.mint : .clear,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
        .accessibilityAddTraits(selection == value ? .isSelected : [])
    }
}

/// A short receipt for a reward or streak confirmed by the practice store.
struct PactCelebration: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let isCoinReward: Bool

    static func coins(_ amount: Int) -> Self {
        Self(title: "+\(amount) \(amount == 1 ? "coin" : "coins")", isCoinReward: true)
    }

    static func streak(_ days: Int) -> Self {
        Self(title: "\(days)-day streak", isCoinReward: false)
    }
}

extension View {
    func pactCelebration(_ event: Binding<PactCelebration?>) -> some View {
        overlay(alignment: .top) {
            if let item = event.wrappedValue {
                PactCelebrationBanner(item: item, event: event)
                    .id(item.id)
                    .padding(.top, 12)
                    .padding(.horizontal, 16)
                    .allowsHitTesting(false)
            }
        }
    }

    func pactEntrance() -> some View {
        modifier(PactEntrance())
    }
}

private struct PactCelebrationBanner: View {
    let item: PactCelebration
    @Binding var event: PactCelebration?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppearanceSettings.self) private var appearance
    @State private var entered = false
    @State private var visible = true

    private var calm: Bool { reduceMotion || appearance.reduceMotion }

    var body: some View {
        HStack(spacing: 9) {
            ZStack {
                if item.isCoinReward {
                    Image("PactToken").resizable().scaledToFit().frame(width: 26, height: 26)
                        .rotationEffect(.degrees(calm || entered ? 0 : -32))
                } else {
                    Image(systemName: "flame.fill").font(.title3).foregroundStyle(PactPalette.amber)
                }
                if !calm {
                    Image(systemName: "sparkle")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(PactPalette.ivory)
                        .opacity(entered ? 0 : 1)
                        .offset(x: entered ? 14 : 1, y: entered ? -13 : 0)
                }
            }
            .scaleEffect(calm || entered ? 1 : 0.64)
            .accessibilityHidden(true)
            Text(item.title).font(.headline.monospacedDigit())
        }
        .foregroundStyle(PactPalette.ivory)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(PactPalette.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(PactPalette.amber.opacity(0.45)))
        .shadow(color: PactPalette.amber.opacity(entered ? 0.12 : 0.35), radius: 12)
        .opacity(visible ? 1 : 0)
        .offset(y: calm || entered ? 0 : -7)
        .sensoryFeedback(.success, trigger: entered)
        .task {
            if calm { entered = true }
            else { withAnimation(.spring(response: 0.36, dampingFraction: 0.64)) { entered = true } }
            AccessibilityNotification.Announcement(item.title).post()
            do {
                try await Task.sleep(for: .seconds(1.8))
                withAnimation(calm ? nil : .easeOut(duration: 0.18)) { visible = false }
                try await Task.sleep(for: .milliseconds(180))
                if event?.id == item.id { event = nil }
            } catch { return }
        }
    }
}

private struct PactEntrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppearanceSettings.self) private var appearance
    @State private var appeared = false

    func body(content: Content) -> some View {
        let calm = reduceMotion || appearance.reduceMotion
        content
            .opacity(appeared || calm ? 1 : 0.75)
            .offset(y: appeared || calm ? 0 : 6)
            .task {
                guard !appeared else { return }
                withAnimation(calm ? nil : .easeOut(duration: 0.23)) { appeared = true }
            }
    }
}
