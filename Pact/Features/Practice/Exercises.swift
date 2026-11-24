import SwiftUI

struct BreathPhase {
    let cue: String
    let seconds: Double
    /// Circle size at the end of the phase, 0 empty to 1 full. Holds keep the previous size.
    let fill: Double
}

struct ExerciseStep {
    let title, detail: String
    let seconds: Int
}

enum Exercise: String, CaseIterable, Identifiable {
    case box, slow, fourSix, grounding, observe, bodyScan, urge, muscles, reflect, reset
    var id: Self { self }

    enum Group: String, CaseIterable {
        case breathing = "Breathing", awareness = "Grounding & awareness", urges = "Urges & tension", reset = "Reflect & reset"
    }
    var group: Group {
        switch self {
        case .box, .slow, .fourSix: .breathing
        case .grounding, .observe, .bodyScan: .awareness
        case .urge, .muscles: .urges
        case .reflect, .reset: .reset
        }
    }
    var title: String {
        switch self {
        case .box: "Box breathing"
        case .slow: "Slow paced breathing"
        case .fourSix: "4-6 breathing"
        case .grounding: "5-4-3-2-1 grounding"
        case .observe: "Mindful observation"
        case .bodyScan: "Body scan"
        case .urge: "Urge surfing"
        case .muscles: "Progressive muscle relaxation"
        case .reflect: "Short reflection"
        case .reset: "One-minute reset"
        }
    }
    var subtitle: String {
        switch self {
        case .box: "Even four-count breaths to steady you"
        case .slow: "Five seconds in, five seconds out"
        case .fourSix: "Longer exhales to calm your body"
        case .grounding: "Use your senses to come back to the room"
        case .observe: "Rest your attention on one object"
        case .bodyScan: "Move your attention from head to feet"
        case .urge: "Ride out a craving without acting on it"
        case .muscles: "Tense and release to let go of tension"
        case .reflect: "A few honest questions, just for you"
        case .reset: "Stop, breathe and choose what’s next"
        }
    }
    var icon: String {
        switch self {
        case .box: "square"
        case .slow: "wind"
        case .fourSix: "lungs"
        case .grounding: "hand.raised"
        case .observe: "eye"
        case .bodyScan: "figure.mind.and.body"
        case .urge: "water.waves"
        case .muscles: "figure.cooldown"
        case .reflect: "text.bubble"
        case .reset: "arrow.counterclockwise"
        }
    }
    var about: String {
        switch self {
        case .box: "Breathe in, hold, breathe out and hold again, four seconds each. Hold only as long as it feels comfortable, or skip the holds."
        case .slow: "Breathe in for five seconds and out for five. About six breaths a minute is a gentle, steady pace."
        case .fourSix: "Breathe in for four seconds and out for six. A longer exhale helps your body settle."
        case .grounding: "Move through your senses one at a time. Go at your own pace and tap Next when you’re ready."
        case .observe: "Choose one nearby object and give it your full attention, as if you’ve never seen it before."
        case .bodyScan: "Notice each part of your body without trying to change it. If your mind wanders, gently come back."
        case .urge: "Urges rise, peak and pass like waves. Instead of fighting the urge, notice it and let it move through."
        case .muscles: "Gently tense each muscle group for a few seconds, then release. Use about half your effort and skip any area that hurts."
        case .reflect: "Think through a few questions. Nothing you think here is saved or shared."
        case .reset: "A quick reset you can do anywhere, in about a minute."
        }
    }
    var pattern: [BreathPhase]? {
        switch self {
        case .box: [.init(cue: "Breathe in", seconds: 4, fill: 1), .init(cue: "Hold gently", seconds: 4, fill: 1),
                    .init(cue: "Breathe out", seconds: 4, fill: 0), .init(cue: "Hold gently", seconds: 4, fill: 0)]
        case .slow: [.init(cue: "Breathe in", seconds: 5, fill: 1), .init(cue: "Breathe out", seconds: 5, fill: 0)]
        case .fourSix: [.init(cue: "Breathe in", seconds: 4, fill: 1), .init(cue: "Breathe out", seconds: 6, fill: 0)]
        default: nil
        }
    }
    var hasHolds: Bool { self == .box }
    var paced: Bool { ![Exercise.grounding, .reflect].contains(self) }
    var steps: [ExerciseStep] {
        switch self {
        case .box, .slow, .fourSix: []
        case .grounding: [
            .init(title: "5 things you can see", detail: "Look around slowly. Name five things, out loud or in your head.", seconds: 30),
            .init(title: "4 things you can feel", detail: "Your feet on the floor, your clothes, the air on your skin.", seconds: 30),
            .init(title: "3 things you can hear", detail: "Listen past the nearest sound for something farther away.", seconds: 30),
            .init(title: "2 things you can smell", detail: "If nothing stands out, name two smells you like.", seconds: 25),
            .init(title: "1 thing you can taste", detail: "Notice your mouth, or take a sip of water.", seconds: 20)]
        case .observe: [
            .init(title: "Choose one object", detail: "A cup, a plant, your own hand. Anything nearby works.", seconds: 15),
            .init(title: "Notice its colors", detail: "Look for light, shade and small changes in color.", seconds: 25),
            .init(title: "Trace its shape", detail: "Follow its edges and curves with your eyes.", seconds: 25),
            .init(title: "Notice its texture", detail: "If you can, touch it. Is it rough, smooth, warm or cool?", seconds: 25),
            .init(title: "Find something new", detail: "Look for one detail you hadn’t noticed before.", seconds: 25),
            .init(title: "Come back", detail: "Take a slow breath and look around the room.", seconds: 10)]
        case .bodyScan: [
            .init(title: "Settle in", detail: "Sit or lie comfortably. Close your eyes or soften your gaze.", seconds: 20),
            .init(title: "Head and face", detail: "Notice your forehead, eyes and jaw. Let them soften.", seconds: 25),
            .init(title: "Neck and shoulders", detail: "Let your shoulders drop away from your ears.", seconds: 25),
            .init(title: "Arms and hands", detail: "Notice any warmth, tingling or heaviness.", seconds: 25),
            .init(title: "Chest and belly", detail: "Feel your breath moving here, without changing it.", seconds: 25),
            .init(title: "Back and hips", detail: "Notice where your body meets the chair, bed or floor.", seconds: 25),
            .init(title: "Legs and feet", detail: "Notice the weight of your legs and the contact of your feet.", seconds: 25),
            .init(title: "Whole body", detail: "Feel your whole body at once, breathing.", seconds: 20)]
        case .urge: [
            .init(title: "Name the urge", detail: "Tell yourself, “I’m having an urge.” You don’t have to act on it.", seconds: 20),
            .init(title: "Find it in your body", detail: "Where do you feel it? Chest, hands, stomach, jaw? Notice its shape.", seconds: 30),
            .init(title: "Rate it", detail: "On a scale of 1 to 10, how strong is it right now?", seconds: 15),
            .init(title: "Breathe with it", detail: "Picture the urge as a wave. Let it rise without fighting it.", seconds: 40),
            .init(title: "Watch it change", detail: "Urges peak and pass. Notice any shift, even a small one.", seconds: 40),
            .init(title: "Rate it again", detail: "Whatever the number, you rode this wave without acting on it.", seconds: 20)]
        case .muscles: [
            .init(title: "Hands: tense", detail: "Make gentle fists and squeeze.", seconds: 5),
            .init(title: "Hands: release", detail: "Let go. Notice the difference.", seconds: 10),
            .init(title: "Shoulders: tense", detail: "Lift your shoulders toward your ears.", seconds: 5),
            .init(title: "Shoulders: release", detail: "Let them drop and stay heavy.", seconds: 10),
            .init(title: "Face: tense", detail: "Gently scrunch your eyes, nose and mouth.", seconds: 5),
            .init(title: "Face: release", detail: "Let your face go completely soft.", seconds: 10),
            .init(title: "Legs: tense", detail: "Press your feet into the floor and tighten your thighs.", seconds: 5),
            .init(title: "Legs: release", detail: "Let your legs rest.", seconds: 10),
            .init(title: "Whole body", detail: "Stay soft and breathe for a few moments.", seconds: 20)]
        case .reflect: [
            .init(title: "What led up to this moment?", detail: "Where are you, who were you with, and how have you been feeling?", seconds: 45),
            .init(title: "What do you need right now?", detail: "Rest, connection, food, movement, or a break from screens?", seconds: 45),
            .init(title: "Why does your pact matter?", detail: "Remind yourself why you started.", seconds: 45),
            .init(title: "One small next step", detail: "Choose one thing you’ll do in the next ten minutes.", seconds: 45)]
        case .reset: [
            .init(title: "Stop", detail: "Pause what you’re doing. Put your phone down if you can.", seconds: 10),
            .init(title: "Breathe", detail: "Take three slow breaths, longer out than in.", seconds: 20),
            .init(title: "Relax", detail: "Drop your shoulders and unclench your jaw.", seconds: 10),
            .init(title: "Look around", detail: "Name three things you can see.", seconds: 10),
            .init(title: "Choose", detail: "Decide what you’ll do next, on purpose.", seconds: 10)]
        }
    }
    var length: String {
        if pattern != nil { return "1–5 min" }
        let total = steps.map(\.seconds).reduce(0, +)
        return total < 90 ? "About 1 min" : "About \(Int((Double(total) / 60).rounded())) min"
    }
}

struct ExerciseLibrary: View {
    var intro: String? = "Guided sessions for a calmer mind. No recording and no coins, just a few quiet minutes."
    let start: (Exercise) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if let intro {
                Text(intro)
                    .font(.subheadline).foregroundStyle(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Exercise.Group.allCases, id: \.self) { group in
                VStack(alignment: .leading, spacing: 10) {
                    SectionCaption(text: group.rawValue)
                    ForEach(Exercise.allCases.filter { $0.group == group }) { item in
                        Button { start(item) } label: {
                            HStack(spacing: 14) {
                                Image(systemName: item.icon).font(.system(size: 19, weight: .medium)).foregroundStyle(Ink.mint)
                                    .frame(width: 44, height: 44).background(Ink.mint.opacity(0.1), in: Circle())
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title).font(.headline).foregroundStyle(Ink.text)
                                    Text(item.subtitle).font(.subheadline).foregroundStyle(Ink.muted)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(item.length).font(.caption.weight(.medium)).foregroundStyle(Ink.muted)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "play.fill").font(.footnote).foregroundStyle(Ink.mint).accessibilityHidden(true)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Ink.card, in: RoundedRectangle(cornerRadius: 20))
                            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Ink.line.opacity(0.6)))
                            .contentShape(RoundedRectangle(cornerRadius: 20))
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Starts a guided session")
                    }
                }
            }
        }
    }
}

struct ExerciseSession: View {
    let exercise: Exercise
    let calm: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @State private var stage = Stage.intro
    @State private var minutes = 2
    @State private var skipHolds = false
    @State private var auto = true
    @State private var banked: TimeInterval = 0
    @State private var started: Date?
    @State private var manualStep = 0
    @State private var spent: TimeInterval = 0
    enum Stage { case intro, running, complete }

    init(exercise: Exercise, calm: Bool) {
        self.exercise = exercise
        self.calm = calm
        _auto = State(initialValue: exercise.paced)
    }

    private var phases: [BreathPhase] {
        let all = exercise.pattern ?? []
        return skipHolds ? all.filter { !$0.cue.hasPrefix("Hold") } : all
    }
    private var total: TimeInterval? {
        if exercise.pattern != nil { return minutes > 0 ? Double(minutes * 60) : nil }
        return auto ? Double(exercise.steps.map(\.seconds).reduce(0, +)) : nil
    }
    private func elapsed(_ now: Date) -> TimeInterval { banked + (started.map { max(0, now.timeIntervalSince($0)) } ?? 0) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { exit() } label: {
                    Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Ink.text)
                        .frame(width: 44, height: 44).background(Ink.surface, in: Circle())
                }
                .accessibilityLabel(stage == .complete ? "Close" : "Exit exercise")
                Spacer()
                SectionCaption(text: exercise.title).lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, 20).padding(.top, 8)
            switch stage {
            case .intro: intro
            case .running: running
            case .complete: complete
            }
        }
        .background(Ink.night.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onChange(of: scene) { _, next in if next != .active { pause() } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var intro: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: exercise.icon).font(.system(size: 30, weight: .medium)).foregroundStyle(Ink.mint)
                    .frame(width: 72, height: 72).background(Ink.mint.opacity(0.1), in: Circle())
                    .accessibilityHidden(true)
                Text(exercise.title).font(.largeTitle).fontDesign(.serif).fixedSize(horizontal: false, vertical: true)
                Text(exercise.about).font(.body).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                PactPanel {
                    VStack(alignment: .leading, spacing: 14) {
                        if exercise.pattern != nil {
                            Text("Timer").font(.headline)
                            Picker("Timer", selection: $minutes) {
                                ForEach([1, 2, 3, 5], id: \.self) { Text("\($0) min").tag($0) }
                                Text("Off").tag(0)
                            }
                            .pickerStyle(.segmented)
                            Text(minutes == 0 ? "Breathe as long as you like, then tap Finish." : "The session ends on its own.")
                                .font(.caption).foregroundStyle(Ink.muted)
                            if exercise.hasHolds {
                                Toggle("Skip the breath holds", isOn: $skipHolds).tint(Ink.mint)
                                Text("Holding your breath is never required. Skip the holds if they feel uncomfortable.")
                                    .font(.caption).foregroundStyle(Ink.muted)
                            }
                        } else {
                            Toggle("Advance automatically", isOn: $auto).tint(Ink.mint)
                            Text(auto ? "Each step moves on after a short timer. You can still skip ahead." : "Go step by step and tap Next when you’re ready.")
                                .font(.caption).foregroundStyle(Ink.muted)
                        }
                    }
                }
                Button { begin() } label: {
                    Label("Begin", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(Ink.night).background(Ink.mint, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(24).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
    }

    private var running: some View {
        TimelineView(.animation(minimumInterval: calm || exercise.pattern == nil ? 0.25 : 1.0 / 30, paused: started == nil)) { clock in
            let t = elapsed(clock.date)
            let finished = total.map { t >= $0 } ?? false
            VStack(spacing: 16) {
                GeometryReader { box in
                    ScrollView {
                        VStack {
                            if exercise.pattern != nil { breathing(t) } else { guided(t) }
                        }
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: box.size.height)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicators(.hidden)
                }
                VStack(spacing: 12) {
                    if let total {
                        Text(clockText(max(0, total - t)) + " left").font(.subheadline.monospacedDigit()).foregroundStyle(Ink.muted)
                    } else if exercise.pattern != nil {
                        Text(clockText(t)).font(.subheadline.monospacedDigit()).foregroundStyle(Ink.muted)
                    }
                    controls(t)
                }
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            }
            .padding(.horizontal, 24).padding(.bottom, 20)
            .frame(maxWidth: 560).frame(maxWidth: .infinity)
            .onChange(of: finished) { _, done in if done { finish(t) } }
        }
    }

    @ViewBuilder private func breathing(_ t: TimeInterval) -> some View {
        let cycle = phases.map(\.seconds).reduce(0, +)
        let position = t.truncatingRemainder(dividingBy: cycle)
        let index = phaseIndex(position)
        let phase = phases[index]
        let begin = phases.prefix(index).map(\.seconds).reduce(0, +)
        let progress = min(1, (position - begin) / phase.seconds)
        let from = phases[(index + phases.count - 1) % phases.count].fill
        let eased = (1 - cos(progress * .pi)) / 2
        let fill = from + (phase.fill - from) * eased
        let left = Int(ceil(phase.seconds - (position - begin)))
        VStack(spacing: 28) {
            ZStack {
                Circle().strokeBorder(Ink.line, lineWidth: 1)
                Circle().fill(Ink.mint.opacity(0.14))
                    .overlay(Circle().strokeBorder(Ink.mint.opacity(0.6), lineWidth: 2))
                    .scaleEffect(calm ? 0.8 : 0.45 + 0.55 * fill)
                VStack(spacing: 6) {
                    Text(phase.cue).font(.title2).fontDesign(.serif).foregroundStyle(Ink.text)
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Text("\(max(1, left))").font(.title3.monospacedDigit()).foregroundStyle(Ink.muted)
                }
                .padding(.horizontal, 40)
            }
            .frame(width: 260, height: 260)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(phase.cue), \(max(1, left)) seconds")
            if calm {
                ProgressView(value: progress).tint(Ink.mint).frame(maxWidth: 220).accessibilityHidden(true)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: index)
    }

    private func phaseIndex(_ position: TimeInterval) -> Int {
        var end = 0.0
        for (i, phase) in phases.enumerated() {
            end += phase.seconds
            if position < end { return i }
        }
        return phases.count - 1
    }

    @ViewBuilder private func guided(_ t: TimeInterval) -> some View {
        let steps = exercise.steps
        let index = auto ? stepIndex(t) : manualStep
        let step = steps[index]
        VStack(alignment: .leading, spacing: 18) {
            Text("Step \(index + 1) of \(steps.count)").font(.subheadline.monospacedDigit()).foregroundStyle(Ink.mint)
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule().fill(i <= index ? Ink.mint : Ink.raised).frame(height: 4)
                }
            }
            .accessibilityHidden(true)
            Text(step.title).font(.largeTitle).fontDesign(.serif).foregroundStyle(Ink.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(step.detail).font(.title3).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            if auto {
                let start = Double(steps.prefix(index).map(\.seconds).reduce(0, +))
                Text("\(max(1, Int(ceil(Double(step.seconds) - (t - start))))) s")
                    .font(.headline.monospacedDigit()).foregroundStyle(Ink.muted)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(index)
        .transition(calm ? .opacity : .opacity.combined(with: .move(edge: .trailing)))
        .animation(calm ? nil : .easeInOut(duration: 0.35), value: index)
        .accessibilityElement(children: .combine)
        .sensoryFeedback(.selection, trigger: index)
    }

    private func stepIndex(_ t: TimeInterval) -> Int {
        var end = 0
        for (i, step) in exercise.steps.enumerated() {
            end += step.seconds
            if t < Double(end) { return i }
        }
        return exercise.steps.count - 1
    }

    private func controls(_ t: TimeInterval) -> some View {
        let guided = exercise.pattern == nil
        let index = auto ? stepIndex(t) : manualStep
        let last = guided && index == exercise.steps.count - 1
        return VStack(spacing: 12) {
            if guided && (!auto || started != nil) {
                Button { next(t) } label: {
                    Label(last ? "Finish" : "Next", systemImage: last ? "checkmark" : "arrow.right")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(Ink.night).background(Ink.mint, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 12) {
                if !guided || auto {
                    Button { started == nil ? resume() : pause() } label: {
                        Label(started == nil ? "Resume" : "Pause", systemImage: started == nil ? "play.fill" : "pause.fill")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(Ink.text).background(Ink.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
                if !guided && total == nil {
                    Button { finish(t) } label: {
                        Label("Finish", systemImage: "checkmark").font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(Ink.night).background(Ink.mint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var complete: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Ink.mint)
                .accessibilityHidden(true)
            Text("Session complete").font(.largeTitle).fontDesign(.serif)
            Text(spent >= 1 ? "You spent \(clockText(spent)) on \(exercise.title.lowercased())." : "Nice work.")
                .font(.body).foregroundStyle(Ink.muted).multilineTextAlignment(.center)
            if exercise == .reflect {
                Text("Nothing you thought about was saved.").font(.footnote).foregroundStyle(Ink.muted)
            }
            Spacer()
            Button { dismiss() } label: {
                Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(Ink.night).background(Ink.mint, in: Capsule())
            }
            .buttonStyle(.plain)
            Button("Do it again") { begin() }.font(.headline).tint(Ink.mint).frame(minHeight: 44)
        }
        .padding(24).frame(maxWidth: 560).frame(maxWidth: .infinity)
    }

    private func begin() {
        banked = 0
        manualStep = 0
        spent = 0
        started = .now
        stage = .running
    }
    private func pause() {
        guard let started else { return }
        banked += max(0, Date.now.timeIntervalSince(started))
        self.started = nil
    }
    private func resume() { if started == nil { started = .now } }
    private func next(_ t: TimeInterval) {
        let steps = exercise.steps
        if auto {
            let index = stepIndex(t)
            guard index < steps.count - 1 else { return finish(t) }
            banked = Double(steps.prefix(index + 1).map(\.seconds).reduce(0, +))
            if started != nil { started = .now }
        } else if manualStep < steps.count - 1 {
            manualStep += 1
        } else {
            finish(t)
        }
    }
    private func finish(_ t: TimeInterval) {
        guard stage == .running else { return }
        spent = total.map { min(t, $0) } ?? t
        started = nil
        stage = .complete
        UIAccessibility.post(notification: .announcement, argument: "Session complete")
    }
    private func exit() {
        started = nil
        dismiss()
    }
    private func clockText(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.down))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
