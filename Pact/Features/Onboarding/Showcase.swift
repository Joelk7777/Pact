import SwiftUI

private let settle = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 1.1)

struct PactWordmark: View {
    var body: some View {
        HStack(spacing: 8) {
            Image("HomeMark").resizable().scaledToFit().frame(height: 30)
            Text("Pact").font(.system(size: 24, weight: .regular, design: .serif)).tracking(-0.5)
        }
        .foregroundStyle(PactPalette.text)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pact")
    }
}

struct OnboardingActionButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.headline)
                .frame(maxWidth: .infinity, minHeight: 56)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(PactPalette.background)
        .background(OnboardingScene.gold, in: Capsule())
    }
}

struct OnboardingBar: View {
    var back: (() -> Void)?
    var trailing: (() -> Void)?
    var trailingTitle = "Log in"

    var body: some View {
        ZStack {
            PactWordmark()
            HStack {
                if let back {
                    Button(action: back) {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back")
                }
                Spacer()
                if let trailing {
                    Button(trailingTitle, action: trailing)
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
            }
        }
        .padding(.top, 10)
        .foregroundStyle(PactPalette.text)
    }
}
