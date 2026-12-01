import SwiftUI
import PencilKit

struct OnboardingScene: View {
    static let gold = Color(rgb: 0xE9BC7C)
    static let ivory = Color(rgb: 0xF3EEE5)
    static let platinum = Color(rgb: 0xA6A6AE)

    var body: some View {
        ZStack {
            Color(rgb: 0x0D0C0A)
            Canvas { context, size in
                var ribbon = Path()
                ribbon.move(to: CGPoint(x: -30, y: size.height * 0.68))
                ribbon.addCurve(to: CGPoint(x: size.width + 30, y: size.height * 0.15),
                                control1: CGPoint(x: size.width * 0.24, y: size.height * 0.34),
                                control2: CGPoint(x: size.width * 0.93, y: size.height * 0.52))
                context.stroke(ribbon, with: .color(Color(rgb: 0x221F1B)), lineWidth: 26)
            }
            .accessibilityHidden(true)
        }
        .ignoresSafeArea()
    }
}

struct BecomingLoopi: View {
    let stage: Int
    let calm: Bool
    var color = "Ivory"
    var waving = false

    var body: some View {
        LoopiArtwork(look: LoopiLook(color: color, motion: waving ? "Waving" : "Idle", smile: waving),
                     moving: !calm, formation: stage)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

struct LoopiStory: View {
    let title: String
    let detail: String
    let actionTitle: String
    let stage: Int
    let calm: Bool
    var color = "Ivory"
    var waving = false
    var back: (() -> Void)?
    var logIn: (() -> Void)?
    var action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnboardingBar(back: back, trailing: logIn).padding(.horizontal, 18)
            GeometryReader { geometry in
                ScrollView {
                    VStack(spacing: 16) {
                        BecomingLoopi(stage: stage, calm: calm, color: color, waving: waving)
                            .frame(height: min(310, max(130, geometry.size.height * 0.54)))
                        Text(title)
                            .font(.largeTitle).fontDesign(.serif)
                            .accessibilityAddTraits(.isHeader)
                        Text(detail)
                            .font(.body)
                            .foregroundStyle(OnboardingScene.platinum)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                    .padding(.horizontal, 24)
                }
            }
            OnboardingActionButton(title: actionTitle, action: action)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
        }
    }
}

struct StarterLoopi: View {
    @Binding var draft: JourneyDraft
    let calm: Bool
    let back: () -> Void
    let next: () -> Void
    private let starters = ["Ivory", "Platinum", "Onyx"]

    var body: some View {
        VStack(spacing: 0) {
            OnboardingBar(back: back).padding(.horizontal, 18)
            ScrollView {
                VStack(spacing: 14) {
                    BecomingLoopi(stage: 4, calm: calm, color: draft.loopiColor)
                        .frame(height: 190)
                    Text("Make Loopi yours.")
                        .font(.largeTitle).fontDesign(.serif)
                        .accessibilityAddTraits(.isHeader)
                    TextField("Nickname (optional)", text: $draft.loopiNickname)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: draft.loopiNickname) { _, name in
                            if name.count > 20 { draft.loopiNickname = String(name.prefix(20)) }
                        }
                    HStack(spacing: 8) {
                        ForEach(starters, id: \.self) { color in
                            Button {
                                draft.loopiColor = color
                            } label: {
                                VStack(spacing: 2) {
                                    BecomingLoopi(stage: 4, calm: true, color: color).frame(height: 62)
                                    Text(color).font(.caption)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(Color(rgb: 0x221F1B), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(draft.loopiColor == color ? OnboardingScene.gold : .clear))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(draft.loopiColor == color ? .isSelected : [])
                        }
                    }
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            Button("Skip") {
                draft.loopiColor = "Ivory"
                draft.loopiNickname = ""
                next()
            }
            .frame(minHeight: 44)
            OnboardingActionButton(title: "Continue", action: next)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
        }
    }
}
