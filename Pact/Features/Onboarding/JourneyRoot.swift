import SwiftUI
import AuthenticationServices
import PencilKit

struct JourneyRoot: View {
    @State private var appearance = AppearanceSettings.live
    @State private var journey = Journey()
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var calm: Bool { reduce || appearance.reduceMotion }
    @State private var opening = true
    @State private var mounted = false
    var body: some View {
        ZStack {
            Ink.night.ignoresSafeArea()
            if !mounted { EmptyView() }
            else if journey.restoring { ProgressView().opacity(opening ? 0 : 1) }
            else if journey.home { PactShell().environment(journey).transition(.opacity) }
            else { ArrivalView(journey: journey) }
            if opening {
                LaunchSplash(calm: calm, ready: !journey.restoring, revealed: { mounted = true }) {
                    withAnimation(.easeOut(duration: calm ? 0.25 : 0.55)) { opening = false }
                }
                .transition(calm ? .opacity : .opacity.combined(with: .scale(scale: 1.03)))
                .zIndex(1)
            }
        }
        .environment(appearance)
        .task {
            journey.startAuthWatch()
            await journey.restore()
        }
        .onOpenURL { journey.open($0) }
    }
}

/// Picks up exactly where the system launch screen leaves off: same black, same mark, same position —
/// then breathes the name and line in before handing off to onboarding.
struct LaunchSplash: View {
    var calm: Bool
    var ready: Bool
    var revealed: () -> Void
    var finish: () -> Void
    @State private var mark = false
    @State private var name = false
    @State private var line = false
    @State private var glow = false
    @State private var held = false

    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(glow || calm ? 0.14 : 0), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: 160
                    )
                )
                .frame(width: 320, height: 320)
                .offset(y: -18)
                .allowsHitTesting(false)
            Image("PactMark")
                .scaleEffect(mark || calm ? 1 : 0.86)
                .opacity(mark || calm ? 1 : 0)
                .overlay(alignment: .bottom) {
                    VStack(spacing: 12) {
                        Text("Pact")
                            .font(.largeTitle.weight(.semibold))
                            .fontDesign(.serif)
                            .opacity(name ? 1 : 0)
                            .offset(y: name || calm ? 0 : 10)
                        Text("Keep your word.")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.62))
                            .opacity(line ? 1 : 0)
                            .offset(y: line || calm ? 0 : 8)
                        Capsule()
                            .fill(.white.opacity(line ? 0.28 : 0))
                            .frame(width: 28, height: 2)
                            .padding(.top, 6)
                    }
                    .fixedSize()
                    .alignmentGuide(.bottom) { $0[.top] - 34 }
                }
        }
        .ignoresSafeArea()
        .foregroundStyle(.white)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pact. Keep your word.")
        .task {
            let ease = Animation.timingCurve(0.23, 1, 0.32, 1, duration: calm ? 0.2 : 0.85)
            withAnimation(ease) { mark = true; glow = true }
            withAnimation(ease.delay(calm ? 0 : 0.28)) { name = true }
            withAnimation(ease.delay(calm ? 0 : 0.52)) { line = true }
            try? await Task.sleep(for: calm ? .milliseconds(280) : .milliseconds(1500))
            revealed()
            try? await Task.sleep(for: calm ? .milliseconds(420) : .milliseconds(1100))
            held = true
        }
        .onChange(of: held && ready) { _, done in if done { finish() } }
    }
}

/// Welcome → seven questions → one cinematic line → signature → account.
struct ArrivalView: View {
    @Bindable var journey: Journey
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(AppearanceSettings.self) private var appearance
    private var calm: Bool { reduce || appearance.reduceMotion }
    @State private var accountBack: Moment = .commitment
    @State private var loggingIn = false
    @State private var sealing = false
    private var moment: Moment { journey.draft.moment }

    private func advance(_ next: Moment) {
        withAnimation(.easeInOut(duration: calm ? 0.15 : 0.42)) { journey.draft.moment = next }
    }

    private func openAccount(logIn: Bool, back: Moment) {
        loggingIn = logIn
        accountBack = back
        advance(.account)
    }

    private func beginJourney() {
        var next = journey.draft
        next.sealed = true
        if next.sealedOn == nil { next.sealedOn = .now }
        if next.intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            next.intention = Journey.storedIntention(promise)
        } else {
            next.intention = Journey.storedIntention(next.intention)
        }
        if next.readyToSign {
            next.goal = next.practiceGoal
            next.target = next.practiceTarget
        }
        next.moment = .account
        withAnimation(.easeInOut(duration: calm ? 0.15 : 0.42)) {
            journey.draft = next
            sealing = false
        }
        if journey.client?.auth.currentSession != nil {
            Task { await journey.saveCurrentPact() }
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch moment {
            case .welcome:
                WelcomeGate(calm: calm,
                            begin: { advance(.interview) },
                            logIn: { openAccount(logIn: true, back: .welcome) })
                    .transition(.opacity)
            case .interview:
                InquiryFlow(draft: $journey.draft,
                            backToWelcome: { advance(.welcome) },
                            logIn: { openAccount(logIn: true, back: .interview) },
                            finished: { advance(.bridge) })
                    .transition(.opacity)
            case .bridge:
                CommitmentBridge(calm: calm,
                                 back: {
                                     journey.draft.inquiry = max(0, Inquiry.pages(for: journey.draft).count - 1)
                                     advance(.interview)
                                 },
                                 proceed: { advance(.commitment) })
                    .transition(.opacity)
            case .commitment:
                PactSigning(draft: $journey.draft, busy: journey.busy,
                            back: { advance(.bridge) },
                            sign: { sealing = true },
                            logIn: { openAccount(logIn: true, back: .commitment) })
                    .transition(.opacity)
            case .account:
                AccountScreen(journey: journey, logIn: loggingIn) {
                    advance(accountBack)
                }
                .transition(.opacity)
            }
            if sealing {
                SealConfirmation(signed: !journey.draft.ink.isEmpty, drawing: (try? PKDrawing(data: journey.draft.ink)) ?? PKDrawing(), calm: calm) {
                    beginJourney()
                }
                .ignoresSafeArea()
                .transition(.opacity)
            }
        }
        .foregroundStyle(.white).tint(.white)
        .sensoryFeedback(.selection, trigger: moment)
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-onboardingSeal"), !sealing {
                if journey.draft.ink.isEmpty, let sample = sampleSignature() { journey.draft.ink = sample }
                sealing = true
            }
            #endif
        }
        .alert("Pact",isPresented: Binding(get:{ journey.message != nil },set:{ if !$0 { journey.message = nil } })) {
            Button("OK") { journey.message = nil }
        } message: { Text(journey.message ?? "") }
    }

    #if DEBUG
    private func sampleSignature() -> Data? {
        let ink = UIColor(red: 0.72, green: 0.90, blue: 0.82, alpha: 1)
        let points = (0...12).map { index -> PKStrokePoint in
            let t = CGFloat(index) / 12
            return PKStrokePoint(location: CGPoint(x: 40 + t * 170, y: 64 - sin(t * .pi) * 24), timeOffset: TimeInterval(t), size: CGSize(width: 3.2, height: 3.2), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let path = PKStrokePath(controlPoints: points, creationDate: .now)
        return PKDrawing(strokes: [PKStroke(ink: PKInk(.pen, color: ink), path: path)]).dataRepresentation()
    }
    #endif
}
