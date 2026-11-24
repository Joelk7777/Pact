import DeviceActivity
import FamilyControls
import ManagedSettings
import SwiftUI

@MainActor @Observable final class Blocking {
    private let authorization = AuthorizationCenter.shared
    private let settings = ManagedSettingsStore(named: .init("Pact"))
    private let selectionKey = "Pact.blocking.selection"
    private let sessionKey = "Pact.blocking.session"
    static let sessionName = DeviceActivityName("pact.session")
    private struct Session: Codable {
        var started: Date
        var ends: Date?
        var scheduled: Bool
    }
    var authorized = false
    var active = false
    var message: String?
    private var session: Session?
    var selection: FamilyActivitySelection {
        didSet {
            if let data = try? PropertyListEncoder().encode(selection) {
                UserDefaults.standard.set(data, forKey: selectionKey)
            }
            if active { apply() }
        }
    }
    var supported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        true
        #endif
    }
    var empty: Bool {
        selection.applicationTokens.isEmpty && selection.categoryTokens.isEmpty && selection.webDomainTokens.isEmpty
    }
    /// True only when this iPhone is actually shielding the selection.
    var enforcing: Bool { supported && active }
    var sessionEnds: Date? { session?.ends }
    var sessionScheduled: Bool { session?.scheduled == true }
    var idleSubtitle: String {
        if !supported { return "Needs a signed iPhone" }
        if !authorized { return "Permission required" }
        return "Choose apps and a duration"
    }
    init() {
        selection = UserDefaults.standard.data(forKey: "Pact.blocking.selection").flatMap {
            try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: $0)
        } ?? FamilyActivitySelection()
        if let data = UserDefaults.standard.data(forKey: sessionKey) {
            session = try? JSONDecoder().decode(Session.self, from: data)
        }
        refresh()
    }
    func remainingLabel(at date: Date) -> String? {
        guard enforcing else { return nil }
        guard let ends = session?.ends else { return "Until you stop" }
        let seconds = Int(ends.timeIntervalSince(date).rounded(.down))
        if seconds <= 0 { return "0:00" }
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
        }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
    func refresh() {
        guard supported else {
            authorized = false
            active = false
            return
        }
        authorized = authorization.authorizationStatus == .approved
        guard authorized else {
            active = false
            return
        }
        if let ends = session?.ends, ends <= .now {
            settings.clearAllSettings()
            DeviceActivityCenter().stopMonitoring([Self.sessionName])
            session = nil
            saveSession()
            active = false
            return
        }
        let shields = settings.shield.applications?.isEmpty == false
            || settings.shield.webDomains?.isEmpty == false
            || settings.shield.applicationCategories != nil
            || settings.shield.webDomainCategories != nil
        active = shields
        if !shields, session != nil {
            session = nil
            saveSession()
        }
    }
    func authorize() async {
        guard supported else {
            message = "Screen Time permission is only available on a signed iPhone."
            return
        }
        do { try await authorization.requestAuthorization(for: .individual) } catch {
            message = "Screen Time access wasn’t granted. Check Screen Time permissions on this iPhone."
        }
        refresh()
    }
    func apply() {
        guard supported, authorized else {
            refresh()
            return
        }
        settings.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        settings.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
        settings.shield.applicationCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        settings.shield.webDomainCategories = selection.categoryTokens.isEmpty ? nil : .specific(selection.categoryTokens)
        refresh()
    }
    func start(minutes: Int?) {
        guard supported else {
            active = false
            session = nil
            saveSession()
            message = "This simulator can’t apply Screen Time shields, so Pact won’t show a session as active."
            return
        }
        guard authorized else {
            message = "Allow Screen Time access before starting a session."
            return
        }
        guard !empty else {
            message = "Choose at least one app, category, or website."
            return
        }
        apply()
        guard active else {
            message = "Shields didn’t turn on. Check Screen Time permission and try again."
            return
        }
        let ends = minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) }
        var scheduled = false
        if let ends {
            scheduled = schedule(until: ends)
        } else {
            DeviceActivityCenter().stopMonitoring([Self.sessionName])
        }
        session = Session(started: .now, ends: ends, scheduled: scheduled)
        saveSession()
        if ends != nil && !scheduled {
            message = "Blocking is on. Pact couldn’t schedule an automatic end, so this session continues until you stop it."
        } else {
            message = nil
        }
    }
    func stop() {
        if supported {
            settings.clearAllSettings()
            DeviceActivityCenter().stopMonitoring([Self.sessionName])
        }
        session = nil
        saveSession()
        message = nil
        refresh()
    }
    private func schedule(until end: Date) -> Bool {
        let start = Calendar.current.dateComponents([.hour, .minute, .second], from: .now)
        let finish = Calendar.current.dateComponents([.hour, .minute, .second], from: end)
        let schedule = DeviceActivitySchedule(intervalStart: start, intervalEnd: finish, repeats: false)
        let center = DeviceActivityCenter()
        center.stopMonitoring([Self.sessionName])
        do {
            try center.startMonitoring(Self.sessionName, during: schedule)
            return true
        } catch { return false }
    }
    private func saveSession() {
        if let session, let data = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(data, forKey: sessionKey)
        } else {
            UserDefaults.standard.removeObject(forKey: sessionKey)
        }
    }
}

enum BlockLength: Int, CaseIterable, Identifiable {
    case quarter = 15, half = 30, hour = 60, two = 120, open = 0
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .quarter: "15 minutes"
        case .half: "30 minutes"
        case .hour: "1 hour"
        case .two: "2 hours"
        case .open: "Until I stop"
        }
    }
    var minutes: Int? { self == .open ? nil : rawValue }
}

struct BlockNowBar: View {
    @Bindable var blocking: Blocking
    var open: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let label = blocking.remainingLabel(at: timeline.date)
            Button(action: open) {
                HStack(spacing: 14) {
                    Image(systemName: "shield.fill")
                        .font(.system(size: 26, weight: .regular))
                        .foregroundStyle(Platinum.highlight)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Block Now")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Platinum.text)
                            .lineLimit(1)
                        Text("Lock in and remove distractions.")
                            .font(.caption)
                            .foregroundStyle(Platinum.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Platinum.accent)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
                .background {
                    ZStack {
                        Capsule().fill(.ultraThinMaterial)
                        Capsule().fill(Platinum.surface.opacity(0.72))
                        Capsule().fill(
                            LinearGradient(
                                colors: [Platinum.highlight.opacity(0.16), Platinum.accent.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                }
                .overlay {
                    Capsule().strokeBorder(
                        LinearGradient(
                            colors: [Platinum.highlight.opacity(0.55), Platinum.line.opacity(0.9)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.75
                    )
                }
                .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
            }
            .buttonStyle(BlockPressStyle(calm: reduceMotion))
            .accessibilityLabel("Block now")
            .accessibilityHint("Opens blocking")
            .accessibilityValue(label ?? "Lock in and remove distractions.")
            .onChange(of: label) { _, next in if next == "0:00" { blocking.stop() } }
        }
    }
}

private struct BlockPressStyle: ButtonStyle {
    var calm: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !calm ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(calm ? nil : .easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct BlockingSettings: View {
    @Environment(Blocking.self) private var blocking
    var body: some View {
        BlockingPanel(blocking: blocking, embedded: true)
    }
}

struct BlockingPanel: View {
    @Bindable var blocking: Blocking
    var embedded = false
    @State private var picker = false
    @State private var length = BlockLength.half
    @Environment(\.dismiss) var dismiss
    var body: some View {
        Group {
            if embedded {
                form
                    .navigationTitle("Blocking")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.visible, for: .navigationBar)
                    .toolbarBackground(Ink.night, for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
            }
            else { NavigationStack { form.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } } } }
        }
        .presentationBackground(Ink.night)
        .onAppear { blocking.refresh() }
    }

    private var form: some View {
        ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Image(systemName: "shield").font(.largeTitle).foregroundStyle(Ink.mint)
                    Text("Block distractions").font(.largeTitle).fontDesign(.serif)
                    Text(blocking.enforcing ? "Blocking is on for this iPhone." : blocking.idleSubtitle).font(.headline)
                    requirements
                    if blocking.supported && !blocking.authorized {
                        Button("Allow Screen Time access") { Task { await blocking.authorize() } }
                            .buttonStyle(.borderedProminent)
                    } else if blocking.supported {
                        selection
                        if blocking.enforcing {
                            activeSession
                        } else {
                            Text("Duration").font(.headline)
                            VStack(spacing: 0) {
                                ForEach(BlockLength.allCases) { option in
                                    Button { length = option } label: {
                                        HStack {
                                            Text(option.title)
                                            Spacer()
                                            if length == option { Image(systemName: "checkmark").foregroundStyle(Ink.mint) }
                                        }
                                        .padding(.vertical, 12).contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                    if option != BlockLength.allCases.last { Divider() }
                                }
                            }
                            Button("Start session") { blocking.start(minutes: length.minutes) }
                                .buttonStyle(.borderedProminent)
                                .disabled(blocking.empty)
                        }
                    }
                    if let message = blocking.message { Text(message).foregroundStyle(Ink.muted) }
                }
                .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Ink.night)
        .familyActivityPicker(isPresented: $picker, selection: $blocking.selection)
    }

    private var requirements: some View {
        Text(blocking.supported
             ? "Pact shields the apps and sites you pick with Screen Time. A timed session also schedules Device Activity so it can end after you leave Pact. Nothing is marked active until the shield is actually on."
             : "Screen Time blocking needs a signed iPhone with the Family Controls entitlement, Screen Time permission, and Apple’s app picker. ManagedSettings applies the shield. Device Activity ends a timer if Pact isn’t open. This simulator can’t do that, so Pact will not pretend a session is active.")
            .font(.callout).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var selection: some View {
        Button("Choose apps and websites") { picker = true }.buttonStyle(.bordered)
        if blocking.empty {
            Text("Nothing selected yet.").foregroundStyle(Ink.muted)
        } else {
            Text(selectionSummary).font(.subheadline).foregroundStyle(Ink.muted)
            ForEach(Array(blocking.selection.applicationTokens), id: \.self) { Label($0) }
            ForEach(Array(blocking.selection.categoryTokens), id: \.self) { Label($0) }
            ForEach(Array(blocking.selection.webDomainTokens), id: \.self) { Label($0) }
        }
    }

    private var selectionSummary: String {
        var parts: [String] = []
        let apps = blocking.selection.applicationTokens.count
        let categories = blocking.selection.categoryTokens.count
        let sites = blocking.selection.webDomainTokens.count
        if apps > 0 { parts.append("\(apps) \(apps == 1 ? "app" : "apps")") }
        if categories > 0 { parts.append("\(categories) \(categories == 1 ? "category" : "categories")") }
        if sites > 0 { parts.append("\(sites) \(sites == 1 ? "website" : "websites")") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder private var activeSession: some View {
        if let label = blocking.remainingLabel(at: .now) {
            Text(label).font(.title.monospacedDigit()).foregroundStyle(Ink.mint)
        }
        Text(blocking.sessionEnds == nil
             ? "Shields stay on until you stop them."
             : blocking.sessionScheduled
                ? "Shields stay on until the timer ends, including while Pact is closed."
                : "Shields are on. Stop the session here if it doesn’t end on its own.")
            .foregroundStyle(Ink.muted)
        Button("Stop blocking") { blocking.stop() }.buttonStyle(.borderedProminent)
    }
}
