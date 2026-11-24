import SwiftUI

private let settle = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 1.1)

struct PactWordmark: View {
    var body: some View {
        HStack(spacing: 8) {
            Image("PactMark").resizable().scaledToFit().frame(height: 22)
            Text("Pact").font(.system(size: 24, weight: .regular, design: .serif)).tracking(-0.5)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pact")
    }
}

private struct WhiteCapsuleButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.headline)
                .frame(maxWidth: .infinity, minHeight: 56)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.black)
        .background(.white, in: Capsule())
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
        .foregroundStyle(.white)
    }
}

/// First screen after launch: who Pact is for, before anyone is asked to sign.
struct WelcomeGate: View {
    var calm: Bool
    var begin: () -> Void
    var logIn: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var headline = 46
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { g in
                Image("Threshold").resizable().scaledToFill()
                    .frame(width: g.size.width, height: g.size.height)
                    .clipped()
                    .scaleEffect(shown || calm ? 1 : 1.06)
                    .overlay(
                        LinearGradient(
                            stops: [
                                .init(color: .black.opacity(0.35), location: 0),
                                .init(color: .black.opacity(0.15), location: 0.35),
                                .init(color: .black.opacity(0.92), location: 1),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)

            VStack(spacing: 0) {
                OnboardingBar(trailing: logIn)
                Spacer(minLength: 20)
                VStack(alignment: .leading, spacing: 16) {
                    Text("A quieter way\nto keep your word.")
                        .font(.system(size: headline, weight: .regular, design: .serif))
                        .tracking(-1.2)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("A private place to change a habit that’s been hard to put down — one day, one promise at a time.")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(shown || calm ? 1 : 0)
                .offset(y: shown || calm ? 0 : 14)
                Spacer(minLength: 24)
                WhiteCapsuleButton(title: "Begin", action: begin)
                    .opacity(shown || calm ? 1 : 0)
                    .padding(.bottom, 10)
            }
            .padding(.horizontal, 26)
            .foregroundStyle(.white)
        }
        .onAppear {
            guard !calm else { return }
            withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 1.1)) { shown = true }
        }
    }
}

/// The first breath after sealing: the promise, restated, over open sky.
struct PromiseHero: View {
    var calm: Bool
    var back: () -> Void
    var proceed: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var headline = 42
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { g in
                Image("Summit").resizable().scaledToFill()
                    .scaleEffect(shown || calm ? 1 : 1.08, anchor: .bottom)
                    .blur(radius: shown || calm ? 0 : 16)
                    .frame(width: g.size.width, height: g.size.height * 0.64)
                    .clipped()
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.42)], startPoint: .top, endPoint: .bottom))
                    .overlay(LinearGradient(stops: [.init(color: .clear, location: 0.45), .init(color: .black.opacity(0.9), location: 1)], startPoint: .top, endPoint: .bottom))
                    .opacity(shown || calm ? 1 : 0)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)

            VStack(spacing: 0) {
                OnboardingBar(back: back)
                Text("Meet the person\nyou promised to be.")
                    .font(.system(size: headline, weight: .regular, design: .serif))
                    .tracking(-1)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 40)
                    .opacity(shown || calm ? 1 : 0)
                    .offset(y: shown || calm ? 0 : 10)
                Text("Your pact is sealed. From here, Pact walks beside you one day at a time.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 18)
                    .padding(.horizontal, 8)
                    .opacity(shown || calm ? 1 : 0)
                    .offset(y: shown || calm ? 0 : 8)
                Spacer(minLength: 24)
                WhiteCapsuleButton(title: "Continue", action: proceed)
                    .opacity(shown || calm ? 1 : 0)
                    .padding(.bottom, 10)
            }
            .padding(.horizontal, 26)
            .foregroundStyle(.white)
        }
        .onAppear {
            guard !calm else { return }
            withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 2.2)) { shown = true }
        }
    }
}

/// A swipeable look at the app's main tabs, ending in sign up or log in.
struct SignUpShowcase: View {
    var calm: Bool
    var back: () -> Void
    var getStarted: () -> Void
    var logIn: () -> Void
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var page = 0
    @State private var terms = false

    private struct Slide {
        let image, title, detail: String
    }

    private let slides = [
        Slide(image: "TourTasks", title: "Three small wins.", detail: "A fresh set of three tasks every day. Record each one and earn coins as you go."),
        Slide(image: "TourCalendar", title: "Every day, kept.", detail: "Your calendar holds the days you kept, the hard ones, and what you wrote about them."),
        Slide(image: "TourAvatar", title: "Someone to grow with.", detail: "Design an avatar that’s yours, from the pose to the hoodie."),
        Slide(image: "TourPanic", title: "Help, in one tap.", detail: "When an urge hits, Panic walks you through breathing, your reasons, and someone to reach."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            OnboardingBar(back: back).padding(.horizontal, 26)
            TabView(selection: $page) {
                ForEach(slides.indices, id: \.self) { index in
                    slide(slides[index]).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            dots.padding(.top, 20).padding(.bottom, 22)
            WhiteCapsuleButton(title: "Get started", action: getStarted)
                .padding(.horizontal, 24)
            Button(action: logIn) {
                (Text("Already have an account? ").foregroundStyle(.white.opacity(0.62)) + Text("Log in").fontWeight(.semibold))
                    .font(.subheadline)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
            Text("By continuing, you agree to our [Terms & Privacy](pact://terms).")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.5))
                .tint(.white)
                .multilineTextAlignment(.center)
                .environment(\.openURL, OpenURLAction { _ in terms = true; return .handled })
                .padding(.top, 6)
                .padding(.bottom, 6)
        }
        .foregroundStyle(.white)
        .background(Color.black.ignoresSafeArea())
        .task(id: page) {
            guard !calm, !voiceOver, page < slides.count - 1 else { return }
            try? await Task.sleep(for: .seconds(4.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.55)) { page += 1 }
        }
        .sensoryFeedback(.selection, trigger: page)
        .sheet(isPresented: $terms) {
            NavigationStack {
                TermsScreen().toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { terms = false } }
                }
            }
        }
    }

    private func slide(_ slide: Slide) -> some View {
        VStack(spacing: 0) {
            PhoneFrame(image: slide.image)
                .frame(maxWidth: 318)
                .frame(maxHeight: .infinity)
                .padding(.top, 20)
                .accessibilityHidden(true)
            VStack(spacing: 10) {
                Text(slide.title)
                    .font(.system(size: 34, weight: .regular, design: .serif))
                    .tracking(-0.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Text(slide.detail)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.62))
                    .multilineTextAlignment(.center)
                    .lineLimit(3, reservesSpace: true)
            }
            .padding(.horizontal, 32)
            .padding(.top, 4)
        }
    }

    private var dots: some View {
        HStack(spacing: 7) {
            ForEach(slides.indices, id: \.self) { index in
                Capsule()
                    .fill(.white.opacity(index == page ? 1 : 0.28))
                    .frame(width: index == page ? 22 : 6, height: 6)
            }
        }
        .animation(settle, value: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(page + 1) of \(slides.count)")
    }
}

/// The top of a real screen inside an iPhone outline, fading out where the crop ends.
private struct PhoneFrame: View {
    let image: String
    private let outer = UnevenRoundedRectangle(topLeadingRadius: 42, topTrailingRadius: 42, style: .continuous)

    var body: some View {
        Image(image).resizable().scaledToFit()
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 35, topTrailingRadius: 35, style: .continuous))
            .overlay(alignment: .top) {
                Capsule().fill(.black).frame(width: 78, height: 23).padding(.top, 8)
            }
            .padding([.horizontal, .top], 7)
            .background(Color(white: 0.05), in: outer)
            .overlay(outer.strokeBorder(LinearGradient(colors: [Color(white: 0.62), Color(white: 0.2)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5))
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.6), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
    }
}
