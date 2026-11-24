import SwiftUI

struct HomeScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(PracticeStore.self) private var store
    @Environment(ProfileStore.self) private var account
    @Environment(Blocking.self) private var blocking
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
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
    @ScaledMetric(relativeTo: .largeTitle) private var dayMetric: CGFloat = 64

    private var theme: SanctuaryTheme { sanctuary.theme }
    private var calm: Bool { reduceMotion || appearance.reduceMotion }
    private var daySize: CGFloat { min(dayMetric, typeSize.isAccessibilitySize ? 52 : 78) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                journeyHero
                VStack(alignment: .leading, spacing: 28) {
                    stats
                    hairline
                    checkIn
                    hairline
                    tasks
                    if actionFailed {
                        Text("That didn’t save. Check your connection and try again.")
                            .font(.footnote)
                            .foregroundStyle(theme.muted)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .background(theme.background)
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
        .confirmationDialog("Record a relapse?", isPresented: $relapse, titleVisibility: .visible) {
            Button("Record relapse", role: .destructive) { Task { await commit(kept: false) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Today is saved as a relapse and your current streak starts over. Your history and personal best stay.")
        }
        .confirmationDialog("Replace today’s relapse?", isPresented: $replaceRelapse, titleVisibility: .visible) {
            Button("I kept my commitment") { Task { await commit(kept: true) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This records today as a kept commitment instead. Your earlier history stays.")
        }
        .alert("Sign in to check in", isPresented: $needsAccount) {
            Button("Sign up or sign in") { journey.endPreview() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("You’re looking around without an account. Check-ins, slips, and your streak are saved with an account.")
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
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 26, weight: .regular))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .foregroundStyle(.white)
    }

    private var journeyHero: some View {
        ZStack(alignment: .bottomLeading) {
            SanctuaryArtwork(artwork: theme.artwork, alignment: .bottom)
                .frame(maxWidth: .infinity)
                .frame(height: heroHeight + topInset)
                .clipped()
                .padding(.top, -topInset)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                header
                Spacer(minLength: 16)
                VStack(alignment: .leading, spacing: 8) {
                    Text(dateLine)
                        .font(.caption2.weight(.medium))
                        .tracking(2.4)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if store.preview {
                        Text("Sign in to keep a streak.")
                            .font(.system(size: min(daySize, 34), weight: .regular, design: .serif))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Check-ins, relapses, and your personal best are saved with your account.")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.78))
                            .fixedSize(horizontal: false, vertical: true)
                    } else if let streak = store.state?.streak {
                        Text("Day \(streak)")
                            .font(.system(size: daySize, weight: .regular, design: .serif))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
                        Text(commitmentLine)
                            .font(.body)
                            .foregroundStyle(.white.opacity(0.78))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ProgressView("Loading your journey")
                            .tint(.white)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 28)
                .shadow(color: .black.opacity(0.45), radius: 12, y: 2)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: heroHeight)
    }

    private var heroHeight: CGFloat {
        let screen = UIScreen.main.bounds.height
        let base: CGFloat
        if screen < 700 { base = 248 }
        else if screen < 860 { base = 312 }
        else { base = min(screen * 0.31, 330) }
        return typeSize.isAccessibilitySize ? base + 28 : base
    }

    private var dateLine: String {
        let key = store.state?.today ?? PracticeDay.localKey(.now)
        var format = Date.FormatStyle.dateTime.weekday(.wide).month(.wide).day()
        format.timeZone = PracticeDay.calendar.timeZone
        return PracticeDay.date(key).formatted(format).uppercased()
    }

    private var commitmentLine: String {
        if store.standing(on: store.today) == .relapse { return "You can begin again today." }
        return "You're keeping your commitment."
    }

    private var stats: some View {
        HStack(alignment: .center, spacing: 0) {
            stat(value: store.state.map { "\($0.streak)" } ?? "—", label: "Current streak")
            statRule
            stat(value: store.state.map { "\($0.longest)" } ?? "—", label: "Longest streak")
            statRule
            stat(value: store.state.map { "\($0.consistency)%" } ?? "—", label: "Consistency")
        }
        .accessibilityElement(children: .combine)
    }

    private var statRule: some View {
        Rectangle()
            .fill(theme.border)
            .frame(width: 0.5, height: 36)
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: typeSize.isAccessibilitySize ? 26 : 32, weight: .regular, design: .serif))
                .monospacedDigit()
                .foregroundStyle(theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption)
                .foregroundStyle(theme.muted)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value)")
    }

    private var hairline: some View {
        Rectangle()
            .fill(theme.border)
            .frame(height: 0.5)
    }

    private var checkIn: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Daily Check-In")
                    .font(.system(size: 26, weight: .regular, design: .serif))
                    .foregroundStyle(theme.text)
                Text(store.preview ? "Sign in to save today’s commitment." : "Did you stay committed today?")
                    .font(.subheadline)
                    .foregroundStyle(theme.muted)
            }
            if store.preview || store.state != nil {
                commitmentButton
                secondaryActions
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 54)
            }
        }
    }

    @ViewBuilder private var commitmentButton: some View {
        let standing = store.standing(on: store.today)
        if standing == .success {
            Label("Commitment kept", systemImage: "checkmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(theme.text)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay(Capsule().strokeBorder(theme.border, lineWidth: 1))
                .accessibilityLabel("Commitment kept today")
        } else {
            Button {
                if store.preview { needsAccount = true }
                else if standing == .relapse { replaceRelapse = true }
                else { Task { await commit(kept: true) } }
            } label: {
                Label("I kept my commitment", systemImage: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(theme.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background { commitmentFill }
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
            }
            .buttonStyle(PressStyle(calm: calm))
            .disabled(!store.preview && (store.busy || store.state == nil))
            .accessibilityHint(standing == .relapse ? "Replaces today’s relapse with a kept commitment" : "Records today as a kept commitment")
        }
    }

    private var commitmentFill: LinearGradient {
        LinearGradient(
            colors: [commitmentHighlight, theme.accent],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var commitmentHighlight: Color {
        theme.id == .threshold ? Platinum.highlight : theme.accent.opacity(0.92)
    }

    private var secondaryActions: some View {
        let standing = store.standing(on: store.today)
        return HStack(spacing: 0) {
            secondary(
                standing == .relapse ? "Recorded today" : "I slipped up",
                icon: "arrow.uturn.backward",
                enabled: standing != .relapse && (store.preview || (!store.busy && store.state != nil))
            ) {
                if store.preview { needsAccount = true }
                else { relapse = true }
            }
            Rectangle().fill(theme.border).frame(width: 0.5, height: 16)
            secondary("Add a reflection", icon: "square.and.pencil", enabled: !store.busy) {
                reflection = DayChoice(id: store.today)
            }
        }
    }

    private func secondary(_ title: String, icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(enabled ? theme.text : theme.muted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var tasks: some View {
        let plan = store.tasks
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today’s Tasks")
                    .font(.system(size: 26, weight: .regular, design: .serif))
                Spacer(minLength: 12)
                if plan.plan != nil {
                    Text("\(plan.doneCount)/\(plan.tasks.count)")
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.muted)
                }
            }
            .padding(.bottom, 8)
            if plan.plan == nil {
                if let error = plan.error {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error).font(.subheadline).foregroundStyle(theme.muted)
                        Button("Retry") { Task { await store.refresh() } }
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                } else {
                    ProgressView("Loading today’s tasks")
                        .frame(maxWidth: .infinity, minHeight: 72)
                }
            } else if plan.tasks.isEmpty {
                Text("Nothing assigned today.")
                    .font(.subheadline)
                    .foregroundStyle(theme.muted)
                    .frame(minHeight: 44)
            } else {
                ForEach(Array(plan.tasks.enumerated()), id: \.element.id) { index, task in
                    taskRow(task)
                    if index < plan.tasks.count - 1 { hairline }
                }
            }
        }
    }

    private func taskRow(_ task: DailyTask) -> some View {
        let done = store.tasks.isDone(task.id)
        return HStack(spacing: 12) {
            Button { openTask = task } label: {
                HStack(alignment: .center, spacing: 14) {
                    Image(systemName: task.icon)
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(theme.text)
                        .frame(width: 28, height: 28)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(task.title)
                            .font(.body)
                            .foregroundStyle(theme.text)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(task.category.title) · \(task.duration)")
                            .font(.caption)
                            .foregroundStyle(theme.muted)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows the task and lets you record")
            Button { Task { actionFailed = !(await store.completeTask(task.id)) } } label: {
                ZStack {
                    Circle()
                        .strokeBorder(done ? theme.text : theme.border, lineWidth: 1.5)
                    if done {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.text)
                    }
                }
                .frame(width: 26, height: 26)
                .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled((!store.preview && store.state == nil) || store.busy || store.tasks.busy || done)
            .accessibilityLabel(done ? "\(task.title) completed" : "Mark \(task.title) complete")
        }
        .padding(.vertical, 4)
    }

    private func commit(kept: Bool) async {
        guard !store.preview else { return }
        let ok = await store.commit(kept: kept)
        actionFailed = !ok
        if ok && kept { keptPulse += 1 }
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
