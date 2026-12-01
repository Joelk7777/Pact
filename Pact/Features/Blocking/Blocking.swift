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
    private(set) var authorizing = false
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
            settings.clearAllSettings()
            DeviceActivityCenter().stopMonitoring([Self.sessionName])
            session = nil
            saveSession()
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
            DeviceActivityCenter().stopMonitoring([Self.sessionName])
            session = nil
            saveSession()
        }
    }
    func authorize() async {
        guard !authorizing else { return }
        guard supported else {
            message = "Screen Time permission is only available on a signed iPhone."
            return
        }
        authorizing = true
        defer { authorizing = false }
        message = nil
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
        // Remove an old schedule before setting shields: stopping monitoring may invoke
        // intervalDidEnd, which clears this named ManagedSettings store.
        DeviceActivityCenter().stopMonitoring([Self.sessionName])
        settings.clearAllSettings()
        session = nil
        active = false
        let ends = minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) }
        if let ends, !schedule(until: ends) {
            saveSession()
            message = "Couldn’t start a timed session. Try again, or choose Until I stop."
            return
        }
        apply()
        guard active else {
            DeviceActivityCenter().stopMonitoring([Self.sessionName])
            saveSession()
            message = "Blocking couldn’t start. Check Screen Time permission and try again."
            return
        }
        session = Session(started: .now, ends: ends, scheduled: ends != nil)
        saveSession()
        message = nil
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
        let start = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: .now)
        let finish = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: end)
        let schedule = DeviceActivitySchedule(intervalStart: start, intervalEnd: finish, repeats: false)
        let center = DeviceActivityCenter()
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
    var homepageStyle = false
    var open: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let label = blocking.remainingLabel(at: timeline.date)
            Button(action: open) {
                HStack(spacing: 8) {
                    Image(systemName: homepageStyle ? "checkmark.shield" : "shield.fill")
                        .font(.body.weight(.semibold))
                    Text(label == nil ? "Block now" : "Blocking")
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let label {
                        Text(label)
                            .font(.subheadline.weight(.medium))
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(homepageStyle ? Platinum.text : Platinum.background)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: homepageStyle ? 44 : 52)
                .background(Capsule().fill(homepageStyle ? Color(rgb: 0x201F1B) : Platinum.highlight))
                .overlay(Capsule().strokeBorder(homepageStyle ? Color(rgb: 0x37332C) : .clear, lineWidth: 1))
            }
            .buttonStyle(BlockPressStyle(calm: reduceMotion))
            .accessibilityLabel("Block now")
            .accessibilityHint("Opens blocking")
            .accessibilityValue(blockingValue(label))
            .onChange(of: label) { _, next in if next == "0:00" { blocking.stop() } }
        }
    }
}

private extension BlockNowBar {
    func blockingValue(_ label: String?) -> String {
        if let label { return "Blocking, \(label) remaining" }
        if !blocking.supported { return "Not available on this simulator" }
        if !blocking.authorized { return "Screen Time permission required" }
        return "Not blocking"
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
    var listOnly = false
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
                    Text(listOnly ? "Block list" : "Block distractions").font(.largeTitle).fontDesign(.serif)
                    if listOnly {
                        Text("Choose what Pact blocks during a focus session.")
                            .foregroundStyle(Ink.muted)
                        if !blocking.supported { requirements }
                    } else {
                        Text(blocking.enforcing ? "Blocking is on for this iPhone." : blocking.idleSubtitle).font(.headline)
                        requirements
                    }
                    if blocking.supported && !blocking.authorized {
                        Button(blocking.authorizing ? "Requesting access…" : "Allow Screen Time access") { Task { await blocking.authorize() } }
                            .disabled(blocking.authorizing)
                            .buttonStyle(.borderedProminent).foregroundStyle(Ink.night)
                    } else if blocking.supported {
                        selection
                        if !listOnly && blocking.enforcing {
                            activeSession
                        } else if !listOnly {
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
                                .buttonStyle(.borderedProminent).foregroundStyle(Ink.night)
                                .disabled(blocking.empty)
                        }
                    }
                    if let message = blocking.message { Text(message).foregroundStyle(Ink.muted) }
                }
                .padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }
        .pactEntrance()
        .background(Ink.night)
        .familyActivityPicker(isPresented: $picker, selection: $blocking.selection)
    }

    private var requirements: some View {
        Text(blocking.supported
             ? "Choose what to block on this iPhone."
             : "Blocking is available on iPhone. It can’t run in the simulator.")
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
        Button("Stop blocking") { blocking.stop() }.buttonStyle(.borderedProminent).foregroundStyle(Ink.night)
    }
}
