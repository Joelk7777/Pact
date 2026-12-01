import FamilyControls
import ManagedSettings
import SwiftUI

struct HomeScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(PracticeStore.self) private var store
    @Environment(Blocking.self) private var blocking
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var daySize = 68.0
    @State private var sheet: Destination?
    @State private var needsAccount = false
    @State private var updatingTask = false
    @State private var taskError: String?
    @State private var celebration: PactCelebration?
    @State private var pendingStreak: Int?

    var sanctuary: SanctuaryID
    var showMilestones: () -> Void

    private enum Destination: Identifiable {
        case profile, notifications, checkIn, blockList, reclaimed, task(DailyTask)

        var id: String {
            switch self {
            case .profile: "profile"
            case .notifications: "notifications"
            case .checkIn: "check-in"
            case .blockList: "block-list"
            case .reclaimed: "reclaimed"
            case .task(let task): "task-" + task.id
            }
        }
    }

    private var streak: Int { max(0, store.state?.streak ?? 0) }
    private var milestone: Int { max(1, store.state?.milestone ?? 7) }
    private var checkedIn: Bool { store.standing(on: store.today) != .open }
    private var dateLine: String {
        var format = Date.FormatStyle.dateTime.weekday(.wide).month(.wide).day()
        format.timeZone = PracticeDay.calendar.timeZone
        return PracticeDay.date(store.today).formatted(format)
    }

    var body: some View {
        GeometryReader { viewport in
            // Taller screens spread extra space across the list above the shared dock.
            let room = min(1, max(0, (viewport.size.height - 530) / 210))
            let gutter: CGFloat = viewport.size.width < 390 ? 20 : 24

            ScrollView {
                VStack(alignment: .leading, spacing: 6 + 24 * room) {
                    hero(room: room, topInset: viewport.safeAreaInsets.top, gutter: gutter)
                    today(rowHeight: 44 + 27 * room, spacing: 4 + 2 * room)
                }
                .padding(.horizontal, gutter)
                .padding(.top, 8 + 10 * room)
                .padding(.bottom, 10)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .background {
            PactPalette.background
                .overlay(alignment: .center) {
                    RadialGradient(colors: [PactPalette.amber.opacity(0.07), .clear],
                                   center: .center, startRadius: 10, endRadius: 270)
                }
                .ignoresSafeArea()
        }
        .refreshable { await store.refresh() }
        .pactCelebration($celebration)
        .onChange(of: store.state?.streak) { previous, current in
            guard let previous, let current, current > previous else { return }
            if sheet == nil { celebration = .streak(current) }
            else { pendingStreak = current }
        }
        .sheet(item: $sheet, onDismiss: showPendingStreak) { route in
            switch route {
            case .profile: NavigationStack { ProfileScreen() }
            case .notifications: NavigationStack { NotificationSettingsScreen() }
            case .checkIn: DailyCheckInScreen()
            case .blockList: BlockingPanel(blocking: blocking, listOnly: true)
            case .reclaimed: reclaimedDetail
            case .task(let task): TaskDetail(task: task)
            }
        }
        .alert("Sign in to check in", isPresented: $needsAccount) {
            Button("Sign up or sign in") { journey.endPreview() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("Check-ins and your streak are saved with an account.")
        }
        #if DEBUG
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-openProfile") { sheet = .profile }
            if ProcessInfo.processInfo.arguments.contains("-openNotifications") { sheet = .notifications }
        }
        #endif
    }

    private func showPendingStreak() {
        guard let pendingStreak else { return }
        self.pendingStreak = nil
        if streak == pendingStreak { celebration = .streak(pendingStreak) }
    }

    private func artwork(topInset: CGFloat, gutter: CGFloat) -> some View {
        GeometryReader { geometry in
            // The landing edge is 56% down this artwork. Align it just above the stats,
            // then dissolve the front face instead of mapping it to the device height.
            let width = geometry.size.width + 2 * gutter
            let landing = geometry.size.height + topInset + 6
            let visibleHeight = landing + 138
            let imageHeight = sanctuary == .threshold ? landing / 0.56 : visibleHeight

            Image(sanctuary == .threshold ? "HomeLanding" : sanctuary.theme.artwork)
                .resizable()
                .frame(width: width, height: imageHeight)
                .frame(width: width, height: visibleHeight, alignment: .top)
                .clipped()
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.18),
                        .init(color: .black, location: landing / visibleHeight),
                        .init(color: .black.opacity(0.68), location: (landing + 45) / visibleHeight),
                        .init(color: .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .offset(x: -gutter, y: -topInset)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func hero(room: CGFloat, topInset: CGFloat, gutter: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            heroHeader(room: room)
                .background(alignment: .top) { artwork(topInset: topInset, gutter: gutter) }
            stats.padding(.top, 8 + 14 * room)
        }
    }

    private func heroHeader(room: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image("HomeMark")
                    .resizable().scaledToFit().frame(width: 38, height: 38)
                    .accessibilityLabel("Pact")
                Spacer()
                Button { sheet = .profile } label: {
                    Image(systemName: "person")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(PactPalette.text)
                        .frame(width: 36, height: 36)
                        .background(Color(rgb: 0x272218).opacity(0.90), in: Circle())
                        .overlay(Circle().strokeBorder(PactPalette.amber.opacity(0.36)))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Profile")
                .padding(.trailing, -5)
            }
            .padding(.bottom, 9 + 33 * room)

            Text(dateLine)
                .font(.caption.weight(.semibold))
                .tracking(2)
                .textCase(.uppercase)
                .foregroundStyle(PactPalette.text)
            Text(store.state == nil && store.preview ? "Your Pact" : "Day \(max(1, streak))")
                .font(.system(size: min(daySize * (0.82 + 0.24 * room), 96), design: .serif))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(PactPalette.text)
                .contentTransition(.numericText())
                .animation(reduceMotion || appearance.reduceMotion ? nil : .easeOut(duration: 0.45), value: streak)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 2 + 7 * room)

            Button(action: showMilestones) {
                HStack(spacing: 12) {
                    GeometryReader { geometry in
                        Capsule().fill(.white.opacity(0.19))
                            .overlay(alignment: .leading) {
                                Capsule().fill(LinearGradient(colors: [PactPalette.amber, Color(rgb: 0xFFE1AE)], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: geometry.size.width * min(1, Double(streak) / Double(milestone)))
                            }
                    }
                    .frame(height: 9)
                    Text("\(streak) / \(milestone) days")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }
                .foregroundStyle(PactPalette.text)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Milestone progress")
            .accessibilityValue("\(streak) of \(milestone) days")
            .animation(reduceMotion || appearance.reduceMotion ? nil : .easeOut(duration: 0.5), value: streak)

        }
    }

    private var stats: some View {
        HStack(spacing: 4) {
            stat("Streak", action: showMilestones) {
                statValue("\(streak)", unit: streak == 1 ? "day" : "days")
            }
            stat("Block list", action: { sheet = .blockList }) {
                blockIcons
            }
            .accessibilityHint("Manage apps and websites")
            stat("Reclaimed", action: { sheet = .reclaimed }) {
                statValue("—", unit: "min")
            }
            .accessibilityValue("Unavailable")
        }
    }

    private func stat<Content: View>(_ title: String, action: @escaping () -> Void, @ViewBuilder value: () -> Content) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(title.uppercased())
                    .font(.caption2.weight(.medium))
                    .tracking(0.9)
                    .foregroundStyle(PactPalette.amber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                value()
                    .frame(minHeight: 27)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func statValue(_ value: String, unit: String) -> some View {
        (Text(value).font(.title2.weight(.semibold)) + Text(" " + unit).font(.caption))
            .foregroundStyle(PactPalette.ivory)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.65)
    }

    private var blockIcons: some View {
        let apps = Array(blocking.selection.applicationTokens.prefix(3))
        let sites = Array(blocking.selection.webDomainTokens.prefix(3 - apps.count))
        let categories = Array(blocking.selection.categoryTokens.prefix(3 - apps.count - sites.count))
        return HStack(spacing: -2) {
            if blocking.empty { blockIcon { Image(systemName: "plus") } }
            ForEach(apps, id: \.self) { token in blockIcon { Label(token).labelStyle(.iconOnly) } }
            ForEach(sites, id: \.self) { token in blockIcon { Label(token).labelStyle(.iconOnly) } }
            ForEach(categories, id: \.self) { token in blockIcon { Label(token).labelStyle(.iconOnly) } }
        }
        .accessibilityHidden(true)
    }

    private func blockIcon<Content: View>(@ViewBuilder label: () -> Content) -> some View {
        label()
            .font(.caption.weight(.medium))
            .foregroundStyle(PactPalette.ivory)
            .saturation(0.25)
            .frame(width: 26, height: 26)
            .background(PactPalette.surface, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(PactPalette.border))
    }

    private var reclaimedDetail: some View {
        NavigationStack {
            ContentUnavailableView("Time reclaimed", systemImage: "hourglass",
                                   description: Text("Pact doesn’t measure minutes saved from blocked apps yet."))
                .background(PactAtmosphere())
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { sheet = nil }
                    }
                }
        }
    }

    private func today(rowHeight: CGFloat, spacing: CGFloat) -> some View {
        let plan = store.tasks
        return VStack(alignment: .leading, spacing: spacing) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today").font(.largeTitle).fontDesign(.serif).accessibilityAddTraits(.isHeader)
                Spacer()
                if plan.plan != nil {
                    Text("\(plan.doneCount + (checkedIn ? 1 : 0)) of \(plan.tasks.count + 1)")
                        .font(.subheadline)
                        .foregroundStyle(PactPalette.muted)
                        .monospacedDigit()
                }
            }
            .padding(.bottom, 5)

            Button {
                if checkedIn { showMilestones() }
                else if store.preview { needsAccount = true }
                else { sheet = .checkIn }
            } label: {
                HomeActionRow(icon: "calendar.badge.checkmark", title: "Daily check-in",
                              detail: checkedIn ? "Checked in today" : "How are you feeling?",
                              done: checkedIn, checkIn: true, rowHeight: rowHeight)
            }
            .buttonStyle(.plain)
            .disabled(store.busy || (!store.preview && store.state == nil))

            ForEach(plan.tasks) { task in
                let done = plan.isDone(task.id)
                HStack(spacing: 6) {
                    Button { sheet = .task(task) } label: {
                        HomeActionLabel(icon: task.icon, title: task.title,
                                        detail: task.duration, coins: coinLabel(task, done: done), crossedOut: done)
                            .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(store.tasks.preview ? "Opens task details. Sign in to earn coins." : "Opens task instructions and recording")

                    Button {
                        guard !updatingTask else { return }
                        updatingTask = true
                        taskError = nil
                        Task {
                            defer { updatingTask = false }
                            if await store.setTask(task.id, done: !done) {
                                if !done, let coins = plan.coins(task.id), coins > 0 {
                                    celebration = .coins(coins)
                                }
                            } else {
                                taskError = plan.error ?? "Couldn’t update this task. Try again."
                            }
                        }
                    } label: {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 21))
                            .foregroundStyle(done ? PactPalette.amber : PactPalette.muted)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(updatingTask || plan.busy || store.busy)
                    .accessibilityLabel(done ? "Uncheck \(task.title)" : "Complete \(task.title)")
                    .padding(.trailing, -10)
                }
                .padding(.vertical, 2)
            }

            if let taskError {
                Text(taskError).font(.footnote).foregroundStyle(PactPalette.muted)
            }

            if let error = plan.error, plan.plan == nil {
                Text(error).font(.footnote).foregroundStyle(PactPalette.muted)
                Button("Retry") { Task { await store.refresh() } }
            } else if plan.plan == nil {
                ProgressView("Loading today’s tasks").padding(.vertical, 8)
            } else if plan.tasks.isEmpty {
                Text("Nothing assigned today.").font(.subheadline).foregroundStyle(PactPalette.muted)
            }
        }
        .foregroundStyle(PactPalette.text)
    }

    private func coinLabel(_ task: DailyTask, done: Bool) -> String? {
        if done {
            guard let coins = store.tasks.coins(task.id), coins > 0 else { return nil }
            return "\(coins) coins"
        }
        return store.tasks.hasUploadedVideo(task.id) ? "10 coins" : "5–10 coins"
    }

}

private struct HomeActionRow: View {
    let icon: String
    let title: String
    let detail: String
    var done = false
    var checkIn = false
    let rowHeight: CGFloat

    var body: some View {
        HStack(spacing: 6) {
            HomeActionLabel(icon: icon, title: title, detail: detail, crossedOut: done && !checkIn)
            Spacer(minLength: 6)
            Image(systemName: done ? "checkmark.circle.fill" : checkIn ? "arrow.right" : "circle")
                .font(.system(size: checkIn && !done ? 16 : 21, weight: .regular))
                .foregroundStyle(done || checkIn ? PactPalette.amber : PactPalette.muted)
                .frame(width: 44)
                .padding(.trailing, -10)
                .accessibilityHidden(true)
        }
        .frame(minHeight: rowHeight)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(done ? "Complete" : "")
    }
}


private struct HomeActionLabel: View {
    let icon: String
    let title: String
    let detail: String
    var coins: String?
    var crossedOut = false

    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(crossedOut)
                HStack(spacing: 7) {
                    Text(detail).foregroundStyle(PactPalette.muted)
                    if let coins {
                        Label {
                            Text(coins)
                        } icon: {
                            Image("PactToken").resizable().scaledToFit().frame(width: 13, height: 13)
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(crossedOut ? PactPalette.muted : PactPalette.amber)
                    }
                }
                .font(.caption)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
