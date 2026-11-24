import SwiftUI

struct SanctuaryArtwork: View {
    var artwork: String
    var alignment: Alignment = .center
    var body: some View {
        Image(artwork)
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .id(artwork)
    }
}

struct SanctuaryChooser: View {
    var selected: SanctuaryID
    var calm: Bool
    var choose: (SanctuaryID) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 12), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(SanctuaryTheme.all) { theme in
                SanctuaryOptionCard(theme: theme, selected: theme.id == selected, calm: calm) {
                    choose(theme.id)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

struct SanctuaryOptionCard: View {
    var theme: SanctuaryTheme
    var selected: Bool
    var calm: Bool
    var choose: () -> Void

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .overlay { SanctuaryArtwork(artwork: theme.artwork) }
                    .clipped()
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "checkmark")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(theme.onAccent)
                            .frame(width: 22, height: 22)
                            .background(theme.accent, in: Circle())
                            .padding(8)
                            .opacity(selected ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                VStack(alignment: .leading, spacing: 4) {
                    Text(theme.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Ink.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(theme.detail)
                        .font(.caption)
                        .foregroundStyle(Ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Ink.card)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? Ink.mint : Ink.line, lineWidth: selected ? 1.5 : 1)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Ink.mint.opacity(selected ? 0.45 : 0), lineWidth: 5)
                    .blur(radius: selected ? 2 : 0)
                    .opacity(calm ? 0 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(theme.name). \(theme.detail)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(.easeInOut(duration: calm ? 0.18 : 0.32), value: selected)
    }
}

struct SanctuaryHomePreview: View {
    var theme: SanctuaryTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionCaption(text: "Home preview")
            VStack(alignment: .leading, spacing: 10) {
                Text("Days strong")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.78))
                Text("0")
                    .font(.system(size: 36, weight: .medium, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                Text("Next milestone · 7 days")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.86))
                Text("7 days remaining")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.72))
                Capsule()
                    .fill(.white.opacity(0.22))
                    .frame(height: 4)
                    .overlay(alignment: .leading) {
                        Capsule().fill(theme.accent).frame(width: 28)
                    }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 148, alignment: .bottomLeading)
            .background {
                SanctuaryArtwork(artwork: theme.artwork)
                    .id(theme.id)
                    .transition(.opacity)
                LinearGradient(colors: [.black.opacity(0.12), .black.opacity(0.78)], startPoint: .top, endPoint: .bottom)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.08)))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Preview of Home with \(theme.name). Days strong, next milestone 7 days.")
        }
    }
}

struct SanctuarySettingsScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(ProfileStore.self) private var profile
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var message: String?

    private var calm: Bool { reduce || appearance.reduceMotion }

    var body: some View {
        ProfilePage(title: "My Sanctuary") {
            Text("The atmosphere of your Pact. You can change it whenever you want.")
                .font(.subheadline)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            SanctuaryChooser(selected: appearance.sanctuary, calm: calm, choose: select)
            SanctuaryHomePreview(theme: appearance.theme)
            if let message {
                Text(message).font(.footnote).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func select(_ id: SanctuaryID) {
        guard id != appearance.sanctuary else { return }
        profile.stageSanctuary(id)
        journey.draft.sanctuary = id
        message = nil
        Task {
            let ok = await profile.saveSanctuary(id)
            guard appearance.sanctuary == id, !ok else { return }
            message = profile.error ?? "Couldn’t sync your Sanctuary. It’s still applied on this iPhone."
        }
    }
}
