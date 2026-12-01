import SwiftUI

let promise = "I commit to building healthier habits, respecting my progress, and continuing to move forward, even when things get difficult."

/// White ink on dark paper — high-contrast for the signature stroke.
let pactInk = OnboardingScene.ivory
let pactPaper = Color(rgb: 0x221F1B)

/// What signing the pact commits someone to. Younger accounts see the same promises without explicit wording.
func pactTerms(explicit: Bool) -> [(title: String, detail: String)] {
    [
        (explicit ? "Step away from porn" : "Step away from the habit",
         explicit ? "I’ll choose not to watch porn, one day at a time." : "I’ll choose not to go back to it, one day at a time."),
        ("Show up every day", "I’ll check in and do my three daily tasks, even the small ones."),
        ("Reach out when it’s hard", "When an urge hits, I’ll open Panic instead of giving in."),
        ("Begin again if I slip", "I’ll be honest about it and start over. A slip doesn’t end the pact."),
    ]
}

struct PactTermsList: View {
    var explicit = true

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(Array(pactTerms(explicit: explicit).enumerated()), id: \.offset) { index, term in
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text("\(index + 1)")
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(.secondary)
                        .frame(width: 14, alignment: .leading)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(term.title).font(.headline)
                        Text(term.detail).font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Read and sign the personal commitment.
struct PactSigning: View {
    @Binding var draft: JourneyDraft
    var busy: Bool
    var back: () -> Void
    var sign: () -> Void
    var logIn: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var headline = 44
    @State private var drawing = false
    @State private var understood = false

    private var signed: Bool { !draft.ink.isEmpty }
    private var ready: Bool { understood && signed }
    private var today: String { Date.now.formatted(date: .long, time: .omitted) }

    var body: some View {
        VStack(spacing: 0) {
            OnboardingBar(back: back, trailing: logIn).padding(.horizontal, 24)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BecomingLoopi(stage: 18, calm: true).frame(height: 76).frame(maxWidth: .infinity)
                    Text("Personal commitment")
                        .font(.caption.weight(.semibold))
                        .tracking(1.6)
                        .foregroundStyle(Platinum.accent)
                    Text("Your Pact.")
                        .font(.system(size: headline, weight: .regular, design: .serif))
                        .tracking(-1.2)
                        .padding(.top, 8)
                        .accessibilityAddTraits(.isHeader)
                    Text("Read what you’re promising. Then sign it, the way you would a document that’s only for you.")
                        .font(.body)
                        .foregroundStyle(Platinum.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(today)
                            .font(.caption)
                            .foregroundStyle(Platinum.secondary)
                            .padding(.bottom, 18)
                        Text("I commit to")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Platinum.secondary)
                            .padding(.bottom, 16)
                        PactTermsList(explicit: draft.explicitTerms)
                        Rectangle().fill(Platinum.line).frame(height: 1).padding(.vertical, 22)
                        Text(promise)
                            .font(.system(.title3, design: .serif))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                        signaturePad.padding(.top, 22)
                    }
                    .padding(22)
                    .background(pactPaper, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                    .padding(.top, 28)

                    Text("Your commitment and any handwritten signature are saved privately with your account. This is a personal promise.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.5))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 16)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(drawing)

            VStack(spacing: 10) {
                Button {
                    understood.toggle()
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: understood ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(understood ? pactInk : .white.opacity(0.35))
                        Text("I’ve read this. I know what I’m promising.")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.82))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isButton)
                .accessibilityValue(understood ? "Checked" : "Unchecked")

                Button(action: sign) {
                    Text("Sign my Pact").font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(PactPalette.background)
                .background(OnboardingScene.gold, in: Capsule())
                .opacity(ready ? 1 : 0.35)
                .disabled(!ready || busy)
                .animation(.easeOut(duration: 0.2), value: ready)

                Button("Agree without a signature") {
                    draft.ink = Data()
                    sign()
                }
                .font(.footnote)
                .foregroundStyle(.white.opacity(understood ? 0.62 : 0.28))
                .frame(minHeight: 44)
                .disabled(!understood || busy)
            }
            .padding(.horizontal, 24)
            .padding(.top, 10)
        }
        .padding(.bottom, 6)
        .foregroundStyle(PactPalette.text)
        .tint(OnboardingScene.gold)
        .background(OnboardingScene())
    }

    private var signaturePad: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Signature")
                .font(.caption.weight(.semibold))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.7))
            ZStack(alignment: .bottomLeading) {
                pactPaper
                InkPad(ink: $draft.ink, canvasWidth: $draft.inkWidth, canvasHeight: $draft.inkHeight, drawing: $drawing)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                Rectangle().fill(OnboardingScene.ivory.opacity(0.55)).frame(height: 1)
                    .padding(.bottom, 28)
                    .allowsHitTesting(false)
                if !signed {
                    Text("Sign here")
                        .font(.system(.subheadline, design: .serif))
                        .italic()
                        .foregroundStyle(.white.opacity(0.38))
                        .padding(.bottom, 38)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 132)
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Platinum.line, lineWidth: 1))
            HStack {
                Text("Signed by hand").font(.caption).foregroundStyle(Platinum.secondary)
                Spacer()
                Button("Clear") { draft.ink = Data() }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(signed ? Platinum.highlight : Platinum.secondary.opacity(0.5))
                    .disabled(!signed)
                    .accessibilityLabel("Clear signature")
            }
        }
    }
}
