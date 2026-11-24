import PencilKit
import SwiftUI
import UserNotifications

struct EditProfileScreen: View {
    @Environment(ProfileStore.self) private var profile
    @Environment(Journey.self) private var journey
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var seeded = false
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        ProfilePage(title: "Edit Profile") {
            VStack(spacing: 8) {
                ProfileAvatar(size: 88)
                Text("Profile photo")
                    .font(.subheadline.weight(.semibold))
                Text("A picture stays off until avatar customization is ready.")
                    .font(.footnote)
                    .foregroundStyle(Ink.muted)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            ProfileEntry(title: "Display name") {
                TextField("Your name", text: $name)
                    .textFieldStyle(.plain)
                    .textInputAutocapitalization(.words)
                    .textContentType(.name)
                    .submitLabel(.done)
                    .onSubmit { Task { await save() } }
            }
            if profile.preview {
                Text("Saved on this iPhone until you leave preview.")
                    .font(.footnote)
                    .foregroundStyle(Ink.muted)
            } else if let email = profile.email {
                VStack(alignment: .leading, spacing: 6) {
                    Text("EMAIL").font(.caption2.weight(.semibold)).tracking(1.4).foregroundStyle(Ink.muted)
                    Text(email).font(.body).textSelection(.enabled)
                    Text("Apple shares this address. Pact doesn’t edit it here.")
                        .font(.footnote)
                        .foregroundStyle(Ink.muted)
                }
            }
            if let message {
                Text(message).font(.footnote).foregroundStyle(Ink.muted)
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving" : "Save") { Task { await save() } }
                    .disabled(saving || !profile.loaded && !profile.preview)
            }
        }
        .onChange(of: name) { _, new in
            let limited = String(new.replacingOccurrences(of: "\n", with: " ").prefix(40))
            if limited != new { name = limited }
        }
        .task {
            if !profile.loaded { await profile.refresh() }
            guard !seeded else { return }
            name = profile.displayName
            seeded = true
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        if await profile.saveName(name) { dismiss() }
        else { message = profile.error }
    }
}

struct PrivacyScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(ProfileStore.self) private var profile

    var body: some View {
        ProfilePage(title: "Privacy & Security") {
            if journey.preview {
                Text("You’re in preview. There’s no account on this screen, and Pact isn’t showing anyone else’s information.")
                    .foregroundStyle(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button { Task { await journey.leave() } } label: {
                    Text("Sign up or sign in")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(Ink.night)
                        .background(Ink.mint, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(journey.busy)
            } else {
                SettingsGroup(title: "This account") {
                    info("Sign-in", "Apple")
                    SettingsDivider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Email").font(.body)
                        if let email = profile.email {
                            Text(email).font(.subheadline).foregroundStyle(Ink.muted).textSelection(.enabled)
                        } else {
                            Text("Apple didn’t share an email for this sign-in.")
                                .font(.subheadline)
                                .foregroundStyle(Ink.muted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
                    SettingsDivider()
                    info("Password", "Apple ID")
                }
                Text("Pact doesn’t keep a password. Apple manages sign-in for this account. Changing that sign-in happens in your Apple ID.")
                    .font(.footnote)
                    .foregroundStyle(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 8) {
                    Link("Apple ID", destination: URL(string: "https://appleid.apple.com")!)
                    Link("iPhone Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                }
                .font(.body)
                Text("Task recordings and Block Now choices stay on this iPhone. Delete Account, under Account actions, removes the Pact account after you confirm with Apple.")
                    .font(.footnote)
                    .foregroundStyle(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func info(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(Ink.muted)
        }
        .font(.body)
        .frame(minHeight: 44)
    }
}

struct CommitmentsScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(PracticeStore.self) private var store
    @Environment(ProfileStore.self) private var profile
    @State private var image: UIImage?
    @State private var failed = false
    @State private var attempt = 0
    @State private var goals = false
    @State private var intention = ""
    @State private var sealedOn = ""

    var body: some View {
        ProfilePage(title: "My Commitments") {
            PactPanel {
                VStack(alignment: .leading, spacing: 14) {
                    SectionCaption(text: journey.preview ? "Preview account" : "Your pact")
                    Text(promise).font(.title2).fontDesign(.serif).fixedSize(horizontal: false, vertical: true)
                    PactTermsList(explicit: profile.explicitTerms)
                    if !intention.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("What you’re changing").font(.caption).foregroundStyle(Ink.muted)
                            Text(intention).font(.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if !sealedOn.isEmpty {
                        Text("Sealed \(sealedOn)").font(.footnote).foregroundStyle(Ink.muted)
                    }
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .renderingMode(.template)
                            .scaledToFit()
                            .foregroundStyle(Ink.text)
                            .frame(maxHeight: 90)
                            .accessibilityLabel("Your signature")
                    }
                    if failed {
                        Button("Retry loading signature") { attempt += 1 }.font(.subheadline)
                    }
                }
            }
            if journey.confirmed, let state = store.state {
                SettingsGroup(title: "Goal") {
                    fact("Goal", state.goal == "abstinence" ? "Quit" : "Cut back")
                    SettingsDivider()
                    fact("Start date", PracticeDay.long(state.start))
                    if state.goal == "reduction" {
                        SettingsDivider()
                        fact("Weekly target", "\(state.target) aligned days")
                    }
                    SettingsDivider()
                    Button { goals = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "slider.horizontal.3").foregroundStyle(Ink.mint).frame(width: 26)
                            Text("Edit goal").font(.body)
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Ink.muted)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else if journey.preview {
                Text("Sign in to save a goal and signature with your Pact. The words above are the pledge you’ll sign.")
                    .font(.footnote)
                    .foregroundStyle(Ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if journey.draft.sealed {
                    SettingsGroup(title: "On this iPhone") {
                        fact("Goal", journey.draft.goal == "abstinence" ? "Quit" : "Cut back")
                        SettingsDivider()
                        fact("Start date", journey.draft.start.formatted(date: .abbreviated, time: .omitted))
                        if journey.draft.goal == "reduction" {
                            SettingsDivider()
                            fact("Weekly target", "\(journey.draft.target) aligned days")
                        }
                    }
                }
            } else if store.error != nil {
                PracticeStatus()
            } else {
                ProgressView("Loading your goal")
            }
        }
        .sheet(isPresented: $goals) { GoalEditor().environment(store).environment(journey) }
        .task(id: attempt) { await loadSignature() }
    }

    private func fact(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(Ink.muted)
            Spacer(minLength: 12)
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.body)
        .frame(minHeight: 44)
    }

    private func loadSignature() async {
        if journey.preview {
            image = previewSignature()
            intention = Journey.storedIntention(journey.draft.intention)
            sealedOn = journey.draft.sealedOn?.formatted(date: .abbreviated, time: .omitted) ?? ""
            failed = false
            return
        }
        guard journey.confirmed else { image = nil; intention = ""; sealedOn = ""; return }
        do {
            failed = false
            if let record = try await journey.pact() {
                intention = record.intention
                sealedOn = sealedLabel(record.completedAt)
            }
            if let data = try await journey.signature() { image = UIImage(data: data) }
        } catch {
            failed = true
        }
    }

    private func sealedLabel(_ value: String) -> String {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        guard let date = fractional.date(from: value) ?? plain.date(from: value) else { return "" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private func previewSignature() -> UIImage? {
        guard let drawing = try? PKDrawing(data: journey.draft.ink), !drawing.strokes.isEmpty else { return nil }
        return drawing.image(from: drawing.bounds.insetBy(dx: -8, dy: -8), scale: 2)
    }
}

struct MotivationScreen: View {
    @Environment(ProfileStore.self) private var profile
    @Environment(PracticeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var seeded = false
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        ProfilePage(title: "My Why") {
            Text(profile.preview
                 ? "Saved on this iPhone until you leave preview. Panic shows the same words."
                 : "Saved with your account. Panic shows the same words.")
                .font(.footnote)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            ProfileEntry(title: "Your motivation") {
                TextField("Why this Pact matters", text: $text, axis: .vertical)
                    .lineLimit(5...10)
                    .textFieldStyle(.plain)
            }
            HStack {
                Text("\(text.count)/400").font(.caption).foregroundStyle(Ink.muted).monospacedDigit()
                Spacer()
            }
            if let message { Text(message).font(.footnote).foregroundStyle(Ink.muted) }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving" : "Save") { Task { await save() } }
                    .disabled(saving)
            }
        }
        .onChange(of: text) { _, new in
            if new.count > 400 { text = String(new.prefix(400)) }
        }
        .task {
            if !profile.loaded { await profile.refresh() }
            guard !seeded else { return }
            let saved = profile.motivation.trimmingCharacters(in: .whitespacesAndNewlines)
            text = saved.isEmpty ? (store.state?.motivation ?? "") : profile.motivation
            seeded = true
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        if await profile.saveMotivation(text) {
            if !profile.preview { await store.refresh() }
            dismiss()
        } else { message = profile.error }
    }
}

struct NotificationSettingsScreen: View {
    @Environment(ProfileStore.self) private var profile
    @Environment(\.scenePhase) private var scenePhase
    @State private var status: UNAuthorizationStatus = .notDetermined
    @State private var scheduled: Set<String> = []
    @State private var time = Date.now
    @State private var ready = false
    @State private var saving = false
    @State private var message: String?
    @State private var timeSave: Task<Void, Never>?

    var body: some View {
        ProfilePage(title: "Notifications") {
            Text(statusLine)
                .font(.footnote)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            SettingsGroup(title: "Reminders") {
                Toggle(isOn: checkinBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Daily check-in")
                        Text("A reminder to check in.").font(.caption).foregroundStyle(Ink.muted)
                    }
                }
                .padding(.vertical, 10)
                .disabled(saving)
                SettingsDivider()
                Toggle(isOn: taskBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Task reminder")
                        Text("A reminder for your daily tasks.").font(.caption).foregroundStyle(Ink.muted)
                    }
                }
                .padding(.vertical, 10)
                .disabled(saving)
                SettingsDivider()
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    .padding(.vertical, 8)
                    .disabled(!ready || saving)
            }
            Text("If both are on, the task reminder follows 30 minutes later. Reminders are scheduled on this iPhone only after notification permission is allowed.")
                .font(.footnote)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            if status == .denied {
                Link("Open iOS Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                    .font(.body)
            }
            if let message { Text(message).font(.footnote).foregroundStyle(Ink.muted) }
            if profile.preview {
                Text("Preview reminders stay on this iPhone and are removed when you leave preview.")
                    .font(.footnote)
                    .foregroundStyle(Ink.muted)
            }
        }
        .task { await reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await reload() } }
        }
        .onChange(of: time) { _, new in
            guard ready, minutes(from: new) != profile.remindMinutes else { return }
            timeSave?.cancel()
            timeSave = Task {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                await saveTime(new)
            }
        }
    }

    private var checkinOn: Bool { status == .authorized && scheduled.contains(PactReminders.checkinID) }
    private var tasksOn: Bool { status == .authorized && scheduled.contains(PactReminders.tasksID) }

    private var checkinBinding: Binding<Bool> {
        Binding(get: { checkinOn }, set: { on in Task { await setCheckin(on) } })
    }

    private var taskBinding: Binding<Bool> {
        Binding(get: { tasksOn }, set: { on in Task { await setTasks(on) } })
    }

    private var statusLine: String {
        if checkinOn || tasksOn { return "Reminders are on for this iPhone." }
        if status != .authorized && (profile.remindCheckin || profile.remindTasks) {
            return "A reminder choice is saved, but notifications aren’t allowed, so nothing is scheduled."
        }
        if status == .denied { return "Notifications are off for Pact in iOS Settings." }
        return "Reminders are off."
    }

    private func reload() async {
        status = await PactReminders.status()
        if status == .authorized { await profile.syncReminders() }
        scheduled = await PactReminders.scheduledIDs()
        if !ready {
            time = date(from: profile.remindMinutes)
            ready = true
        }
    }

    private func setCheckin(_ on: Bool) async {
        await update(checkin: on, tasks: profile.remindTasks, enabling: on)
    }

    private func setTasks(_ on: Bool) async {
        await update(checkin: profile.remindCheckin, tasks: on, enabling: on)
    }

    private func update(checkin: Bool, tasks: Bool, enabling: Bool) async {
        saving = true
        defer { saving = false }
        if enabling {
            status = await PactReminders.requestAccess()
            guard status == .authorized else {
                scheduled = await PactReminders.scheduledIDs()
                message = status == .denied
                    ? "Notifications are off for Pact. Allow them in iOS Settings to turn reminders on."
                    : "Notifications weren’t allowed."
                return
            }
        }
        let saved = await profile.saveReminders(checkin: checkin, tasks: tasks, minutes: profile.remindMinutes)
        status = await PactReminders.status()
        scheduled = await PactReminders.scheduledIDs()
        if !saved {
            message = profile.error
        } else if enabling && scheduled.isDisjoint(with: [PactReminders.checkinID, PactReminders.tasksID]) {
            message = "The reminder couldn’t be scheduled."
        } else {
            message = nil
        }
    }

    private func saveTime(_ date: Date) async {
        let saved = await profile.saveReminders(
            checkin: profile.remindCheckin,
            tasks: profile.remindTasks,
            minutes: minutes(from: date))
        scheduled = await PactReminders.scheduledIDs()
        if !saved { message = profile.error }
    }

    private func date(from minutes: Int) -> Date {
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        return Calendar.current.date(from: parts) ?? .now
    }

    private func minutes(from date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return min(1439, max(0, (parts.hour ?? 20) * 60 + (parts.minute ?? 0)))
    }
}

struct AppearanceScreen: View {
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ProfilePage(title: "Appearance") {
            SettingsGroup(title: "My Sanctuary") {
                NavigationLink {
                    SanctuarySettingsScreen()
                } label: {
                    HStack(spacing: 14) {
                        SanctuaryArtwork(artwork: appearance.theme.artwork)
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appearance.theme.name)
                                .foregroundStyle(Ink.text)
                            Text(appearance.theme.meaning)
                                .font(.caption)
                                .foregroundStyle(Ink.muted)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Ink.muted)
                    }
                    .frame(minHeight: 52)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("My Sanctuary, \(appearance.theme.name)")
            }
            Text("Your Sanctuary sets the colors and atmosphere of Pact.")
                .font(.footnote)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            SettingsGroup(title: "Motion") {
                Toggle("Reduce Motion", isOn: Binding(
                    get: { appearance.reduceMotion },
                    set: { appearance.reduceMotion = $0 }
                ))
                .padding(.vertical, 8)
            }
            Text(reduceMotion && !appearance.reduceMotion
                 ? "iOS Reduce Motion is on, so Pact keeps motion quiet."
                 : "Pact also follows the iOS Reduce Motion setting. This choice is saved on this iPhone.")
                .font(.footnote)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct HelpScreen: View {
    var body: some View {
        ProfilePage(title: "Help & Support") {
            help("Check in", "Open Home and check in for today. Your streak and coins come from completed check-ins.")
            help("Panic and your why", "Panic is above Block Now on every tab except Home. The words you save in My Why appear there.")
            help("Blocking", "Block Now and Blocking Preferences use the same Screen Time selection on this iPhone. A simulator can’t enforce it.")
            help("Recordings", "Videos you record on a task stay on this iPhone. Open Private Task Recordings to play or delete them.")
            help("Preview", "Preview lets you look around without an account. It doesn’t save to Pact or open anyone else’s information.")
            help("Deleting an account", "Delete Account asks you to confirm with Apple. Deletion is permanent.")
        }
    }

    private func help(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(body).font(.subheadline).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            Divider()
        }
    }
}

struct TermsScreen: View {
    var body: some View {
        ProfilePage(title: "Terms & Privacy") {
            Text("This summarizes how this version of Pact handles information.")
                .font(.footnote)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            section("Account", "Sign-in is Apple. Pact doesn’t store a password.")
            section("Saved to your account", "Your display name, motivation, reminder choices, Sanctuary, commitment, signature, and practice entries belong to your account. Onboarding answers are short codes: why you came, an age range, and what tends to make urges stronger. Pact does not store a written history of the habit.")
            section("Kept on this iPhone", "Task videos, the Block Now selection, and Reduce Motion stay on the device.")
            section("Reminders", "Pact schedules a check-in or task reminder only after you allow notifications.")
            section("Deletion", "Deleting your account removes the account and its personal records. Messages already kept as moderation evidence can remain without your account attached.")
        }
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(body).font(.subheadline).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct AboutScreen: View {
    @Environment(AppearanceSettings.self) private var appearance

    var body: some View {
        ProfilePage(title: "About Pact") {
            VStack(alignment: .leading, spacing: 8) {
                PactLogo(size: 72)
                    .padding(.bottom, 8)
                Text("Pact").font(.title.weight(.semibold))
                Text("A private commitment, kept on your terms.")
                    .font(.body)
                    .foregroundStyle(Ink.muted)
                Text(versionText).font(.footnote).foregroundStyle(Ink.muted)
                Text("Sanctuary · \(appearance.theme.name)").font(.footnote).foregroundStyle(Ink.muted)
            }
        }
    }

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(version) (\(build))"
    }
}

private struct ProfileEntry<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(Ink.muted)
            content
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Ink.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.065)))
        }
    }
}
