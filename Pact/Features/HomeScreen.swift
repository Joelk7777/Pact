import SwiftUI

struct HomeScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(PracticeStore.self) private var store
    @Environment(ProfileStore.self) private var account
    @Environment(Blocking.self) private var blocking
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    var sanctuary: SanctuaryID
    @State private var openTask: DailyTask?
    @State private var profile = false
    @State private var notifications = false
    @State private var reflection: DayChoice?
    @State private var relapse = false
    @State private var replaceRelapse = false
    @State private var actionFailed = false
    @State private var needsAccount = false
    @State private var keptPulse = 0
    @State private var topInset: CGFloat = 59
    @ScaledMetric(relativeTo: .largeTitle) private var dayMetric: CGFloat = 68

    private var theme: SanctuaryTheme { sanctuary.theme }
    private var calm: Bool { reduceMotion || appearance.reduceMotion }
    private var daySize: CGFloat { min(dayMetric, typeSize.isAccessibilitySize ? 48 : 76) }
    private var hairline: Color { contrast == .increased ? Platinum.secondary : Platinum.line }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                journeyHero
                VStack(alignment: .leading, spacing: 32) {
                    if let state = store.state, !store.preview {
                        MilestoneTrack(longest: state.longest, calm: calm)
                    }
                    stats
                    checkIn
                    tasks
                    if actionFailed {
                        Text("That didn’t save. Check your connection and try again.")
                            .font(.footnote)
                            .foregroundStyle(Platinum.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .background(Platinum.background)
        .overlay(alignment: .top) {
            LinearGradient(
                stops: [
                    .init(color: Platinum.background, location: 0),
                    .init(color: Platinum.background.opacity(0.92), location: 0.45),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: topInset)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
        }
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: HomeTopInsetKey.self, value: geo.safeAreaInsets.top)
            }
        }
        .onPreferenceChange(HomeTopInsetKey.self) { if $0 > 0 { topInset = $0 } }
        .refreshable { await store.refresh() }
        .animation(nil, value: sanctuary)
        .sensoryFeedback(.success, trigger: keptPulse)
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-openProfile") { profile = true }
            if ProcessInfo.processInfo.arguments.contains("-openNotifications") { notifications = true }
        }
        #endif
        .sheet(isPresented: $notifications) {
            NavigationStack { NotificationSettingsScreen() }
                .environment(account)
                .presentationDragIndicator(.visible)
                .presentationBackground(theme.background)
        }
        .sheet(item: $openTask) { task in
            TaskDetail(task: task)
                .presentationDragIndicator(.visible)
                .presentationBackground(theme.background)
        }
        .sheet(isPresented: $profile) {
            NavigationStack { ProfileScreen() }
                .environment(journey)
                .environment(store)
                .environment(account)
                .environment(blocking)
                .environment(appearance)
                .presentationDragIndicator(.visible)
                .presentationBackground(theme.background)
        }
        .sheet(item: $reflection) { DayEditor(day: $0.id) }
        .confirmationDialog("Record a setback?", isPresented: $relapse, titleVisibility: .visible) {
            Button("Record setback", role: .destructive) { Task { await commit(kept: false) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Today is saved as a setback and the current streak starts over. Your history, personal best, and milestones stay.")
        }
        .confirmationDialog("Change today to stayed committed?", isPresented: $replaceRelapse, titleVisibility: .visible) {
            Button("Stayed committed") { Task { await commit(kept: true) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This updates today’s record. It does not create a second check-in, and your earlier history stays.")
        }
        .alert("Sign in to check in", isPresented: $needsAccount) {
            Button("Sign up or sign in") { journey.endPreview() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("You’re looking around without an account. Check-ins, setbacks, and your streak are saved with an account.")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                PactLogo(size: 22)
                Text("Pact")
                    .font(.system(size: 22, weight: .regular, design: .serif))
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Pact")
            Spacer(minLength: 12)
            Button { profile = true } label: {
                Image(systemName: "person")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.black.opacity(0.42)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var journeyHero: some View {
        ZStack(alignment: .bottomLeading) {
            SanctuaryArtwork(artwork: theme.artwork, alignment: .center)
                .frame(maxWidth: .infinity)
                .frame(height: heroHeight + topInset)
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.28),
                            .init(color: Platinum.background.opacity(0.45), location: 0.62),
                            .init(color: Platinum.background, location: 0.9),
                            .init(color: Platinum.background, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .clipped()
                .padding(.top, -topInset)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 12)
                VStack(alignment: .leading, spacing: 8) {
                    Text(dateLine)
                        .font(.caption.weight(.medium))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    dayTitle
                    Text(supportLine)
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
                .shadow(color: .black.opacity(0.45), radius: 16, y: 4)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: heroHeight)
    }

    @ViewBuilder private var dayTitle: some View {
        if store.preview {
            Text("Sign in to keep a streak.")
                .font(.system(size: min(daySize, 34), weight: .regular, design: .serif))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        } else if let streak = store.state?.streak {
            Text("Day \(streak)")
                .font(.system(size: daySize, weight: .regular, design: .serif))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .contentTransition(.numericText(countsDown: false))
                .accessibilityLabel("Day \(streak)")
        } else {
            ProgressView("Loading your journey")
                .tint(.white)
        }
    }

    private var heroHeight: CGFloat {
        let screen = UIScreen.main.bounds.height
        let base: CGFloat = min(max(screen * 0.33, 260), 320)
        return typeSize.isAccessibilitySize ? min(base, 250) : base
    }

    private var dateLine: String {
        let key = store.state?.today ?? PracticeDay.localKey(.now)
        var format = Date.FormatStyle.dateTime.weekday(.wide).month(.wide).day()
        format.timeZone = PracticeDay.calendar.timeZone
        return PracticeDay.date(key).formatted(format).uppercased()
    }

    private var supportLine: String {
        if store.preview { return "Check-ins, setbacks, and your personal best are saved with your account." }
        if store.standing(on: store.today) == .relapse { return "You can begin again today." }
        if store.state == nil { return "Your day will appear here." }
        if (store.state?.streak ?? 0) == 0 { return "Today can be the day you begin." }
        return "You're keeping your commitment."
    }

    private var stats: some View {
        HStack(alignment: .center, spacing: 0) {
            stat(icon: "trophy", value: number(store.state?.longest), label: "Personal Best")
            statRule
            stat(icon: "checkmark.circle", value: tasksValue, label: "Tasks Completed")
            statRule
            stat(icon: "percent", value: consistencyValue, label: "Consistency")
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Platinum.surface))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(hairline, lineWidth: 1))
        .accessibilityElement(children: .contain)
    }

    private var tasksValue: String {
        guard !store.preview, let count = store.state?.tasksCompleted else { return "—" }
        return String(count)
    }

    private var consistencyValue: String {
        guard !store.preview, let percent = store.state?.reportedConsistency else { return "—" }
        return "\(percent)%"
    }

    private func number(_ value: Int?) -> String {
        guard !store.preview, let value else { return "—" }
        return String(value)
    }

    private var statRule: some View {
        Rectangle().fill(hairline).frame(width: 1, height: 52)
    }

    private func stat(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.medium))
                .foregroundStyle(Platinum.secondary)
                .frame(height: 16)
            Text(value)
                .font(.system(size: typeSize.isAccessibilitySize ? 26 : 30, weight: .regular, design: .serif))
                .monospacedDigit()
                .foregroundStyle(Platinum.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Platinum.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value)")
    }

    private var checkIn: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Daily Check-In")
                    .font(.system(size: 28, weight: .regular, design: .serif))
                    .foregroundStyle(Platinum.text)
                Text(store.preview ? "Sign in to save today’s commitment." : "How did you do today?")
                    .font(.subheadline)
                    .foregroundStyle(Platinum.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if store.preview || store.state != nil {
                if typeSize.isAccessibilitySize { Color.clear.frame(height: 36) }
                checkActions
                if let recorded {
                    Text(recorded)
                        .font(.footnote)
                        .foregroundStyle(Platinum.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button {
                    reflection = DayChoice(id: store.today)
                } label: {
                    Label("Add a reflection", systemImage: "square.and.pencil")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Platinum.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(store.busy)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 54)
            }
        }
    }

    private var recorded: String? {
        guard !store.preview else { return nil }
        switch store.standing(on: store.today) {
        case .success: return "Recorded for today. You can change it."
        case .relapse: return "Recorded as a setback. You can change it."
        case .open: return nil
        }
    }

    @ViewBuilder private var checkActions: some View {
        let standing = store.standing(on: store.today)
        let columns = typeSize.isAccessibilitySize
        if columns {
            VStack(spacing: 10) {
                stayedButton(standing)
                setbackButton(standing)
            }
        } else {
            HStack(spacing: 10) {
                stayedButton(standing)
                setbackButton(standing)
            }
        }
    }

    private func stayedButton(_ standing: DayStanding) -> some View {
        let filled = standing != .relapse
        return Button {
            if store.preview { needsAccount = true }
            else if standing == .relapse { replaceRelapse = true }
            else if standing == .open { Task { await commit(kept: true) } }
        } label: {
            checkLabel("Stayed committed", filled: filled, recorded: standing == .success)
        }
        .buttonStyle(PressStyle(calm: calm))
        .disabled(!store.preview && (standing == .success || store.busy || store.state == nil))
        .accessibilityHint(standing == .relapse ? "Updates today’s setback to a kept commitment" : "Records today as stayed committed")
    }

    private func setbackButton(_ standing: DayStanding) -> some View {
        let filled = standing == .relapse
        return Button {
            if store.preview { needsAccount = true }
            else if standing != .relapse { relapse = true }
        } label: {
            checkLabel("Had a setback", filled: filled, recorded: standing == .relapse)
        }
        .buttonStyle(PressStyle(calm: calm))
        .disabled(!store.preview && (standing == .relapse || store.busy || store.state == nil))
        .accessibilityHint("Records today as a setback")
    }

    private func checkLabel(_ title: String, filled: Bool, recorded: Bool) -> some View {
        HStack(spacing: 8) {
            if recorded {
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.bold))
            }
            Text(title)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(filled ? Platinum.background : Platinum.text)
        .frame(maxWidth: .infinity, minHeight: 54)
        .padding(.horizontal, 10)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(filled ? Platinum.accent : Platinum.elevated)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(filled ? Platinum.accent : hairline, lineWidth: 1)
        }
    }

    private var tasks: some View {
        let plan = store.tasks
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Today’s Tasks")
                    .font(.system(size: 28, weight: .regular, design: .serif))
                    .foregroundStyle(Platinum.text)
                Spacer(minLength: 8)
                if plan.plan != nil, !plan.tasks.isEmpty {
                    Text("\(plan.doneCount) of \(plan.tasks.count) completed")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Platinum.secondary)
                        .multilineTextAlignment(.trailing)
                }
            }
            if plan.plan == nil {
                if let error = plan.error {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error).font(.subheadline).foregroundStyle(Platinum.secondary)
                        Button("Retry") { Task { await store.refresh() } }
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ProgressView("Loading today’s tasks")
                        .frame(maxWidth: .infinity, minHeight: 72)
                }
            } else if plan.tasks.isEmpty {
                Text("Nothing assigned today.")
                    .font(.subheadline)
                    .foregroundStyle(Platinum.secondary)
                    .frame(minHeight: 44)
            } else if typeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    ForEach(plan.tasks) { taskCard($0) }
                }
            } else {
                Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                    GridRow(alignment: .top) {
                        ForEach(plan.tasks) { taskCard($0) }
                    }
                }
            }
        }
    }

    private func taskCard(_ task: DailyTask) -> some View {
        let done = store.tasks.isDone(task.id)
        return Button { openTask = task } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Image(systemName: task.icon)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Platinum.text)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Platinum.elevated))
                    Spacer(minLength: 0)
                    Color.clear.frame(width: 28, height: 28)
                }
                Text(task.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Platinum.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                HStack(spacing: 4) {
                    Text(task.duration)
                        .font(.caption2)
                        .foregroundStyle(Platinum.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 2)
                    reward(task)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Platinum.surface))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button { Task { actionFailed = !(await store.setTask(task.id, done: !done)) } } label: {
                ZStack {
                    Circle().fill(done ? Platinum.accent : Platinum.surface)
                    Circle().strokeBorder(done ? Platinum.accent : hairline, lineWidth: 1.5)
                    if done {
                        Image(systemName: "checkmark")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Platinum.background)
                    }
                }
                .frame(width: 22, height: 22)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled((!store.preview && store.state == nil) || store.busy || store.tasks.busy)
            .accessibilityLabel(done ? "Uncheck \(task.title)" : "Mark \(task.title) complete")
        }
        .accessibilityElement(children: .contain)
        .accessibilityHint("Shows the task and lets you record")
    }

    @ViewBuilder private func reward(_ task: DailyTask) -> some View {
        if store.preview {
            Text("Preview")
                .font(.caption2)
                .foregroundStyle(Platinum.secondary)
        } else {
            Image("PactToken")
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
            Text(rewardText(task))
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Platinum.accent)
        }
    }

    private func rewardText(_ task: DailyTask) -> String {
        if let coins = store.tasks.coins(task.id) { return "+\(coins)" }
        return "+5"
    }

    private func commit(kept: Bool) async {
        guard !store.preview else { return }
        let ok = await store.commit(kept: kept)
        actionFailed = !ok
        if ok && kept { keptPulse += 1 }
    }
}

/// Permanent day marks. Filled nodes follow the personal best, so a setback cannot erase them.
private struct MilestoneTrack: View {
    var longest: Int
    var calm: Bool
    private let marks: [(day: Int, title: String)] = [
        (7, "First week"),
        (14, "Two weeks"),
        (30, "A month"),
        (90, "A season"),
        (365, "A year")
    ]

    var body: some View {
        let earned = marks.filter { longest >= $0.day }
        let next = marks.first { longest < $0.day }
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Capsule()
                    .fill(Platinum.line)
                    .frame(height: 2)
                GeometryReader { geo in
                    let span = CGFloat(max(marks.count - 1, 1))
                    let filled = CGFloat(max(earned.count - 1, 0)) / span
                    Capsule()
                        .fill(Platinum.accent)
                        .frame(width: max(0, geo.size.width * filled), height: 2)
                        .frame(maxHeight: .infinity, alignment: .center)
                        .animation(calm ? nil : .easeOut(duration: 0.35), value: longest)
                }
                HStack(spacing: 0) {
                    ForEach(Array(marks.enumerated()), id: \.offset) { index, mark in
                        node(earned: longest >= mark.day)
                        if index < marks.count - 1 { Spacer(minLength: 4) }
                    }
                }
            }
            .frame(height: 22)
            .accessibilityHidden(true)
            Text(caption(next: next, earned: earned.count))
                .font(.caption)
                .foregroundStyle(Platinum.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility(next: next, earned: earned))
    }

    private func node(earned: Bool) -> some View {
        Circle()
            .fill(earned ? Platinum.accent : Platinum.background)
            .overlay(Circle().strokeBorder(earned ? Platinum.accent : Platinum.secondary.opacity(0.7), lineWidth: 1.5))
            .frame(width: 11, height: 11)
    }

    private func caption(next: (day: Int, title: String)?, earned: Int) -> String {
        if let next {
            return earned > 0 ? "Kept · Next, \(next.title)" : "Next · \(next.title)"
        }
        return "Every milestone kept"
    }

    private func accessibility(next: (day: Int, title: String)?, earned: [(day: Int, title: String)]) -> String {
        let kept = earned.isEmpty ? "None kept yet." : "Permanently kept: \(earned.map(\.title).joined(separator: ", "))."
        let upcoming = next.map { "Next is \($0.title)." } ?? "Every milestone is kept."
        return "Sanctuary milestones. \(kept) \(upcoming) A setback does not remove a kept milestone."
    }
}

private struct HomeTopInsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct PressStyle: ButtonStyle {
    var calm: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !calm ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(calm ? nil : .easeOut(duration: 0.16), value: configuration.isPressed)
    }
}
