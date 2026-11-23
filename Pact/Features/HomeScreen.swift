import SwiftUI

struct HomeScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(PracticeStore.self) private var store
    @Environment(ProfileStore.self) private var account
    @Environment(Blocking.self) private var blocking
    @Environment(AppearanceSettings.self) private var appearance
    var sanctuary: SanctuaryID
    @Binding var selected: PactTab
    @State private var profile = false
    @State private var notifications = false
    @State private var reflection: DayChoice?
    @State private var relapse = false
    @State private var replaceRelapse = false
    @State private var actionFailed = false
    var body: some View {
        let theme = sanctuary.theme
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    journeyCard
                    stats
                    tasks
                    calendarShortcut
                    PracticeStatus()
                    if actionFailed {
                        Text("That didn’t save. Check your connection and try again.").font(.footnote).foregroundStyle(theme.muted)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 12)
            }
            .id(sanctuary)
            .scrollIndicators(.hidden)
        }
        .background(theme.background)
        .animation(nil, value: sanctuary)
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
                .presentationBackground(sanctuary.theme.background)
        }
        .sheet(isPresented: $profile) {
            NavigationStack { ProfileScreen() }
                .environment(journey)
                .environment(store)
                .environment(account)
                .environment(blocking)
                .environment(appearance)
                .presentationDragIndicator(.visible)
                .presentationBackground(sanctuary.theme.background)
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
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "square.stack.3d.up.fill").foregroundStyle(sanctuary.theme.accent)
            Text("Pact").font(.title2.weight(.semibold))
            Spacer()
            CoinBalance()
            Button { notifications = true } label: {
                Image(systemName: "bell").font(.body.weight(.semibold))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Notifications")
            Button { profile = true } label: {
                Image(systemName: "person.crop.circle").font(.title2)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
    }

    private var journeyCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            progressHero
            if !store.preview, let s = store.state {
                VStack(alignment: .leading, spacing: 14) {
                    Text(s.goal == "abstinence" ? "Goal · Quit" : "This week · \(s.goalDays) of \(s.target) aligned days")
                        .font(.caption).foregroundStyle(sanctuary.theme.muted)
                    Text("Calendar days in \(s.zone.replacingOccurrences(of: "_", with: " ")). A missed check-in is not a relapse.")
                        .font(.caption2).foregroundStyle(sanctuary.theme.muted)
                    commitmentActions(s)
                    Button("Write a reflection") { reflection = DayChoice(id: s.today) }
                        .font(.subheadline).frame(minHeight: 44)
                }
                .padding(20)
            }
        }
        .background(sanctuary.theme.surface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.065)))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private var progressHero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("YOUR JOURNEY")
                .font(.caption2.weight(.semibold))
                .tracking(2.2)
                .foregroundStyle(.white.opacity(0.72))
            if store.preview {
                Text("Sign in to keep a streak.")
                    .font(.title3)
                    .foregroundStyle(.white)
                Text("Check-ins, relapses, and your personal best are saved with your account.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            } else if let s = store.state {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(s.streak)")
                        .font(.system(size: 56, weight: .medium, design: .serif))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text("Days strong")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.86))
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(s.streak) days strong")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Next milestone")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                    Text(milestoneTitle(s))
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(remainingLine(s))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.82))
                }
                milestoneBar(s)
            } else {
                ProgressView("Loading your journey")
                    .tint(.white)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .bottomLeading)
        .background {
            SanctuaryArtwork(artwork: sanctuary.theme.artwork)
            LinearGradient(colors: [.black.opacity(0.18), .black.opacity(0.82)], startPoint: .top, endPoint: .bottom)
        }
    }

    private func milestoneTitle(_ s: PracticeState) -> String {
        s.milestone == 0 ? "365 days" : "\(s.milestone) days"
    }

    private func remainingLine(_ s: PracticeState) -> String {
        if s.milestone == 0 { return "Milestone reached" }
        return s.remaining == 1 ? "1 day remaining" : "\(s.remaining) days remaining"
    }

    private func milestoneBar(_ s: PracticeState) -> some View {
        let progress = s.milestone == 0 ? 1.0 : min(1, Double(s.streak) / Double(max(s.milestone, 1)))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.22))
                Capsule().fill(sanctuary.theme.accent).frame(width: geo.size.width * progress)
            }
        }
        .frame(height: 4)
        .accessibilityLabel("Progress to the next milestone")
        .accessibilityValue(s.milestone == 0 ? "Complete" : "\(s.streak) of \(s.milestone) days")
    }

    @ViewBuilder private func commitmentActions(_ s: PracticeState) -> some View {
        let standing = store.standing(on: s.today)
        VStack(alignment: .leading, spacing: 8) {
            if standing == .success {
                Label("Checked in today", systemImage: "checkmark").foregroundStyle(sanctuary.theme.accent).frame(minHeight: 44)
            } else if standing == .relapse {
                Text("Relapse recorded today").frame(minHeight: 44)
                Button("I kept my commitment instead") { replaceRelapse = true }
                    .buttonStyle(.bordered).disabled(store.busy)
            } else {
                Button("I kept my commitment") { Task { await commit(kept: true) } }
                    .buttonStyle(.borderedProminent).disabled(store.busy)
            }
            if standing != .relapse {
                Button("Record a relapse") { relapse = true }
                    .frame(minHeight: 44).disabled(store.busy)
            }
        }
    }

    private var stats: some View {
        HStack(alignment: .top, spacing: 8) {
            stat("Daily tasks", store.state.map { "\($0.dailyCount)/\(PracticeActivity.daily.count)" } ?? "—", "Completed today")
            stat("Consistency", store.state.map { "\($0.consistency)%" } ?? "—", consistencyDetail)
            stat("Personal best", store.state.map { "\($0.longest)" } ?? "—", "Longest streak")
        }
    }

    private var consistencyDetail: String {
        guard let s = store.state, s.window > 0 else { return "Sign in to track" }
        return "\(s.confirmed) of \(s.window) days"
    }

    private func stat(_ title: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(sanctuary.theme.muted).lineLimit(1).minimumScaleFactor(0.75)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(detail).font(.caption2).foregroundStyle(sanctuary.theme.muted).lineLimit(2).minimumScaleFactor(0.8)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .background(sanctuary.theme.surface, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.065)))
        .accessibilityElement(children: .combine)
    }

    private var tasks: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { selected = .tasks } label: {
                HStack {
                    Text("Daily tasks").font(.title3.weight(.semibold))
                    Spacer()
                    if let s = store.state {
                        Text("\(s.dailyCount)/\(PracticeActivity.daily.count)").font(.subheadline.monospacedDigit()).foregroundStyle(sanctuary.theme.muted)
                    }
                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(sanctuary.theme.muted)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain)
            ForEach(Array(PracticeActivity.daily.prefix(3))) { activity in
                HStack(spacing: 8) {
                    Button { selected = .tasks } label: {
                        HStack(spacing: 12) {
                            Image(systemName: activity.icon).foregroundStyle(sanctuary.theme.accent).frame(width: 24)
                            Text(activity.title).foregroundStyle(sanctuary.theme.text)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Button { Task { actionFailed = !(await store.completeTask(activity.id)) } } label: {
                        Image(systemName: store.state?.done.contains(activity.id) == true ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(store.state?.done.contains(activity.id) == true ? sanctuary.theme.accent : sanctuary.theme.muted)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.state == nil || store.busy || store.state?.done.contains(activity.id) == true)
                    .accessibilityLabel(store.state?.done.contains(activity.id) == true ? "\(activity.title) completed" : "Mark \(activity.title) complete")
                }
            }
        }
    }

    private var calendarShortcut: some View {
        Button { selected = .calendar } label: {
            HStack(spacing: 14) {
                Image(systemName: "calendar").foregroundStyle(sanctuary.theme.accent).frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Calendar").font(.headline)
                    Text("Kept days, relapses, and reflections").font(.caption).foregroundStyle(sanctuary.theme.muted)
                }
                Spacer()
                Image(systemName: "arrow.up.right").font(.footnote).foregroundStyle(sanctuary.theme.muted)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(sanctuary.theme.surface, in: RoundedRectangle(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.065)))
        }.buttonStyle(.plain)
    }

    private func commit(kept: Bool) async {
        actionFailed = !(await store.commit(kept: kept))
    }
}
