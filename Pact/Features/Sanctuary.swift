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
                    .aspectRatio(4 / 3, contentMode: .fit)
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
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(.easeInOut(duration: calm ? 0.18 : 0.32), value: selected)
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
            SanctuaryChooser(selected: appearance.sanctuary, calm: calm, choose: select)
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
