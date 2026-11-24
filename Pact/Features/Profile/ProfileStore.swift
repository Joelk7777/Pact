import Foundation
import Supabase
import UserNotifications

struct ProfileSnapshot: Codable {
    var displayName = ""
    var motivation = ""
    var remindCheckin = false
    var remindTasks = false
    var remindMinutes = 1200
    var sanctuary = ""
    var arrival = ""
    var ageBand = ""
    var guardianAck = false
    var struggle = ""
    var lastEpisode = ""
    var urgeTimes: [String] = []
    var triggers: [String] = []
    var aim = ""

    private enum CodingKeys: String, CodingKey {
        case displayName, motivation, remindCheckin, remindTasks, remindMinutes, sanctuary
        case arrival, ageBand, guardianAck, struggle, lastEpisode, urgeTimes, triggers, aim
    }

    init(displayName: String = "", motivation: String = "", remindCheckin: Bool = false, remindTasks: Bool = false, remindMinutes: Int = 1200, sanctuary: String = "", arrival: String = "", ageBand: String = "", guardianAck: Bool = false, struggle: String = "", lastEpisode: String = "", urgeTimes: [String] = [], triggers: [String] = [], aim: String = "") {
        self.displayName = displayName
        self.motivation = motivation
        self.remindCheckin = remindCheckin
        self.remindTasks = remindTasks
        self.remindMinutes = remindMinutes
        self.sanctuary = sanctuary
        self.arrival = arrival
        self.ageBand = ageBand
        self.guardianAck = guardianAck
        self.struggle = struggle
        self.lastEpisode = lastEpisode
        self.urgeTimes = urgeTimes
        self.triggers = triggers
        self.aim = aim
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        displayName = try values.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        motivation = try values.decodeIfPresent(String.self, forKey: .motivation) ?? ""
        remindCheckin = try values.decodeIfPresent(Bool.self, forKey: .remindCheckin) ?? false
        remindTasks = try values.decodeIfPresent(Bool.self, forKey: .remindTasks) ?? false
        remindMinutes = try values.decodeIfPresent(Int.self, forKey: .remindMinutes) ?? 1200
        sanctuary = try values.decodeIfPresent(String.self, forKey: .sanctuary) ?? ""
        arrival = try values.decodeIfPresent(String.self, forKey: .arrival) ?? ""
        ageBand = try values.decodeIfPresent(String.self, forKey: .ageBand) ?? ""
        guardianAck = try values.decodeIfPresent(Bool.self, forKey: .guardianAck) ?? false
        struggle = try values.decodeIfPresent(String.self, forKey: .struggle) ?? ""
        lastEpisode = try values.decodeIfPresent(String.self, forKey: .lastEpisode) ?? ""
        urgeTimes = try values.decodeIfPresent([String].self, forKey: .urgeTimes) ?? []
        triggers = try values.decodeIfPresent([String].self, forKey: .triggers) ?? []
        aim = try values.decodeIfPresent(String.self, forKey: .aim) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(displayName, forKey: .displayName)
        try values.encode(motivation, forKey: .motivation)
        try values.encode(remindCheckin, forKey: .remindCheckin)
        try values.encode(remindTasks, forKey: .remindTasks)
        try values.encode(remindMinutes, forKey: .remindMinutes)
        try values.encode(sanctuary, forKey: .sanctuary)
        try values.encode(arrival, forKey: .arrival)
        try values.encode(ageBand, forKey: .ageBand)
        try values.encode(guardianAck, forKey: .guardianAck)
        try values.encode(struggle, forKey: .struggle)
        try values.encode(lastEpisode, forKey: .lastEpisode)
        try values.encode(urgeTimes, forKey: .urgeTimes)
        try values.encode(triggers, forKey: .triggers)
        try values.encode(aim, forKey: .aim)
    }
}

enum PactReminders {
    static let checkinID = "pact.reminder.checkin"
    static let tasksID = "pact.reminder.tasks"

    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func requestAccess() async -> UNAuthorizationStatus {
        let center = UNUserNotificationCenter.current()
        let current = await center.notificationSettings().authorizationStatus
        if current == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        return await center.notificationSettings().authorizationStatus
    }

    static func scheduledIDs() async -> Set<String> {
        Set(await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier))
    }

    /// Schedules only after iOS has authorized alerts. Otherwise pending Pact reminders are removed.
    static func apply(checkin: Bool, tasks: Bool, minutes: Int) async -> Set<String> {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [checkinID, tasksID])
        guard await center.notificationSettings().authorizationStatus == .authorized else { return [] }
        if checkin {
            try? await center.add(make(checkinID, "Daily check-in", "A moment to check in with your Pact.", minutes))
        }
        if tasks {
            let when = checkin ? (minutes + 30) % 1440 : minutes
            try? await center.add(make(tasksID, "Task reminder", "Your Pact tasks are waiting.", when))
        }
        return await scheduledIDs()
    }

    static func clear() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [checkinID, tasksID])
    }

    private static func make(_ id: String, _ title: String, _ body: String, _ minutes: Int) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        var parts = DateComponents()
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        return UNNotificationRequest(
            identifier: id,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: true))
    }
}

@MainActor @Observable
final class ProfileStore {
    private(set) var displayName = ""
    private(set) var motivation = ""
    private(set) var remindCheckin = false
    private(set) var remindTasks = false
    private(set) var remindMinutes = 1200
    private(set) var email: String?
    private(set) var loaded = false
    private(set) var preview = false
    private(set) var remindersActive = false
    private(set) var sanctuary: SanctuaryID = .threshold
    private(set) var arrival = ""
    private(set) var ageBand = ""
    private(set) var guardianAck = false
    private(set) var struggle = ""
    private(set) var lastEpisode = ""
    private(set) var urgeTimes: [String] = []
    private(set) var triggers: [String] = []
    private(set) var aim = ""
    var younger: Bool { ageBand == "13_15" || ageBand == "16_17" }
    var explicitTerms: Bool { ["18_24", "25_34", "35_plus"].contains(ageBand) }
    var error: String?
    private var client: SupabaseClient?
    private var saved = ProfileSnapshot()
    private var revision = 0
    private var sanctuaryEpoch = 0
    private var sanctuaryDirty = false
    private var write: Task<Bool, Never>?
    static let previewFile = URL.applicationSupportDirectory.appending(path: "profile-preview.json")

    var resolvedName: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return preview ? "Preview" : "Pact member"
    }

    var hasWhy: Bool { !motivation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func configure(_ journey: Journey) {
        client = journey.client
        preview = journey.preview
        email = preview ? nil : currentEmail()
    }

    func refresh() async {
        let epoch = sanctuaryEpoch
        _ = await write?.value
        if preview {
            if let data = try? Data(contentsOf: Self.previewFile),
               let stored = try? JSONDecoder().decode(ProfileSnapshot.self, from: data) {
                adopt(stored, sanctuaryEpoch: epoch)
            } else if epoch == sanctuaryEpoch {
                sanctuary = AppearanceSettings.live.sanctuary
            }
            email = nil
            loaded = true
            error = nil
            await syncReminders()
            return
        }
        guard let client else { return }
        do {
            let row = try await loadProfile(client)
            adopt(row, sanctuaryEpoch: epoch)
            email = currentEmail()
            loaded = true
            error = nil
            await syncReminders()
        } catch {
            if !loaded { self.error = "Couldn’t load your profile." }
        }
    }

    func saveName(_ name: String) async -> Bool {
        displayName = Self.cleanName(name)
        revision += 1
        return await persistLatest()
    }

    func saveMotivation(_ text: String) async -> Bool {
        let cleaned = Self.cleanWhy(text)
        if preview {
            motivation = cleaned
            revision += 1
            return await persistLatest()
        }
        guard let client else {
            error = "Couldn’t save your reason. Check the connection and try again."
            return false
        }
        do {
            struct Reason: Encodable { let reason: String }
            try await client.rpc("set_motivation", params: Reason(reason: cleaned)).execute()
            motivation = cleaned
            error = nil
            return true
        } catch {
            self.error = "Couldn’t save your reason. Check the connection and try again."
            return false
        }
    }

    func stageSanctuary(_ id: SanctuaryID) {
        sanctuaryEpoch += 1
        sanctuaryDirty = true
        sanctuary = id
        AppearanceSettings.live.sanctuary = id
    }

    func saveSanctuary(_ id: SanctuaryID) async -> Bool {
        stageSanctuary(id)
        if preview {
            revision += 1
            let saved = await persistLatest()
            if saved, sanctuary == id { sanctuaryDirty = false }
            return saved
        }
        let prior = write
        let task = Task { () -> Bool in
            _ = await prior?.value
            return await self.commitSanctuary(id)
        }
        write = task
        return await task.value
    }

    func saveFocus(arrival: String, ageBand: String, guardianAck: Bool, struggle: String, lastEpisode: String, urgeTimes: [String], triggers: [String], aim: String) async -> Bool {
        let next = (
            arrival: Self.code(arrival, Inquiry.arrival.map(\.id)),
            ageBand: Self.code(ageBand, ["13_15", "16_17", "18_24", "25_34", "35_plus"]),
            guardianAck: guardianAck,
            struggle: Self.code(struggle, Inquiry.struggle.map(\.id)),
            lastEpisode: Self.code(lastEpisode, Inquiry.last.map(\.id)),
            urgeTimes: urgeTimes.filter { Inquiry.times.map(\.id).contains($0) },
            triggers: triggers.filter { Inquiry.triggers.map(\.id).contains($0) },
            aim: Self.code(aim, Inquiry.aims.map(\.id))
        )
        let minor = next.ageBand == "13_15" || next.ageBand == "16_17"
        guard !next.arrival.isEmpty, !next.aim.isEmpty, !next.urgeTimes.isEmpty, !next.triggers.isEmpty, !minor || next.guardianAck else {
            error = minor ? "A parent or guardian needs to agree before these answers can be saved." : "Choose the answers Pact needs, or skip the optional ones."
            return false
        }
        self.arrival = next.arrival
        self.ageBand = next.ageBand
        self.guardianAck = minor && next.guardianAck
        self.struggle = next.struggle
        self.lastEpisode = next.lastEpisode
        self.urgeTimes = next.urgeTimes
        self.triggers = next.triggers
        self.aim = next.aim
        if preview {
            revision += 1
            return await persistLatest()
        }
        guard let client else {
            error = "Couldn’t save these answers. Check the connection and try again."
            return false
        }
        struct Focus: Encodable {
            let arrival, age_band, struggle_span, last_episode, aim: String
            let guardian_ack: Bool
            let urge_times, urge_triggers: [String]
        }
        do {
            try await client.rpc("set_practice_focus", params: Focus(
                arrival: next.arrival,
                age_band: next.ageBand,
                struggle_span: next.struggle,
                last_episode: next.lastEpisode,
                aim: next.aim,
                guardian_ack: minor && next.guardianAck,
                urge_times: next.urgeTimes,
                urge_triggers: next.triggers
            )).execute()
            saved = snapshot
            error = nil
            return true
        } catch {
            adopt(saved)
            self.error = "Couldn’t save these answers. Check the connection and try again."
            return false
        }
    }

    /// Panic leads with the redirect that matches when urges tend to show up.
    var panicRedirects: [(title: String, detail: String)] {
        var items = [
            ("Take a walk", "Step outside or walk to another room."),
            ("Drink water", "Get a glass of water and finish it."),
            ("Do push-ups", "Do a short set, even five."),
            ("Step away", "Leave the phone in another room for a minute.")
        ]
        func lead(_ title: String) {
            guard let index = items.firstIndex(where: { $0.0 == title }) else { return }
            let item = items.remove(at: index)
            items.insert(item, at: 0)
        }
        if triggers.contains("bored") { lead("Do push-ups") }
        if triggers.contains("stress") { lead("Take a walk") }
        if urgeTimes.contains("night") || urgeTimes.contains("evening") { lead("Step away") }
        if triggers.contains("phone") {
            items.insert(("Put the phone down", "Set it face down across the room before you do anything else."), at: 0)
        }
        if younger { items.removeAll { $0.0 == "Do push-ups" } }
        return Array(items.prefix(4))
    }

    func saveReminders(checkin: Bool, tasks: Bool, minutes: Int) async -> Bool {
        remindCheckin = checkin
        remindTasks = tasks
        remindMinutes = min(1439, max(0, minutes))
        revision += 1
        return await persistLatest()
    }

    func syncReminders() async {
        let ids = await PactReminders.apply(checkin: remindCheckin, tasks: remindTasks, minutes: remindMinutes)
        let allowed = await PactReminders.status() == .authorized
        remindersActive = allowed && (ids.contains(PactReminders.checkinID) || ids.contains(PactReminders.tasksID))
    }

    private func persistLatest() async -> Bool {
        let previous = write
        let task = Task { () -> Bool in
            _ = await previous?.value
            return await self.commit(self.snapshot, revision: self.revision)
        }
        write = task
        return await task.value
    }

    private func commit(_ next: ProfileSnapshot, revision sent: Int) async -> Bool {
        do {
            if preview {
                try FileManager.default.createDirectory(at: Self.previewFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(next).write(to: Self.previewFile, options: [.atomic, .completeFileProtection])
            } else if let client {
                guard let id = client.auth.currentUser?.id else { throw ProfileSaveError.signedOut }
                struct Patch: Encodable {
                    let display_name: String
                    let remind_checkin, remind_tasks: Bool
                    let remind_minutes: Int
                }
                let patch = Patch(
                    display_name: next.displayName,
                    remind_checkin: next.remindCheckin,
                    remind_tasks: next.remindTasks,
                    remind_minutes: next.remindMinutes)
                let rows: [ProfileID] = try await client.from("profiles").update(patch).eq("id", value: id).select("id").execute().value
                if rows.isEmpty { throw ProfileSaveError.notSaved }
            } else {
                throw ProfileSaveError.signedOut
            }
            if revision == sent {
                saved = next
                error = nil
                await syncReminders()
            }
            return true
        } catch {
            if revision == sent { adopt(saved) }
            self.error = preview
                ? "Couldn’t save this on your iPhone."
                : "Couldn’t save your profile. Check the connection and try again."
            return false
        }
    }

    private func commitSanctuary(_ id: SanctuaryID) async -> Bool {
        do {
            guard let client, let owner = client.auth.currentUser?.id else { throw ProfileSaveError.signedOut }
            struct Patch: Encodable { let sanctuary_theme: String }
            let rows: [ProfileID] = try await client.from("profiles")
                .update(Patch(sanctuary_theme: id.rawValue))
                .eq("id", value: owner)
                .select("id")
                .execute()
                .value
            if rows.isEmpty { throw ProfileSaveError.notSaved }
            if sanctuary == id {
                saved.sanctuary = id.rawValue
                sanctuaryDirty = false
                error = nil
            }
            return true
        } catch {
            if sanctuary == id {
                self.error = "Couldn’t sync your Sanctuary. It’s still applied on this iPhone."
            }
            return false
        }
    }

    private var snapshot: ProfileSnapshot {
        ProfileSnapshot(
            displayName: displayName, motivation: motivation, remindCheckin: remindCheckin, remindTasks: remindTasks,
            remindMinutes: remindMinutes, sanctuary: sanctuary.rawValue, arrival: arrival, ageBand: ageBand,
            guardianAck: guardianAck, struggle: struggle, lastEpisode: lastEpisode, urgeTimes: urgeTimes, triggers: triggers, aim: aim)
    }

    static func rememberPreview(_ draft: JourneyDraft) {
        var stored = (try? Data(contentsOf: previewFile)).flatMap { try? JSONDecoder().decode(ProfileSnapshot.self, from: $0) } ?? ProfileSnapshot()
        stored.arrival = draft.arrival
        stored.ageBand = ["13_15", "16_17", "18_24", "25_34", "35_plus"].contains(draft.ageBand) ? draft.ageBand : ""
        stored.guardianAck = draft.guardianAck
        stored.struggle = draft.struggle
        stored.lastEpisode = draft.lastEpisode
        stored.urgeTimes = draft.urgeTimes
        stored.triggers = draft.triggers
        stored.aim = draft.aim
        try? FileManager.default.createDirectory(at: previewFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(stored).write(to: previewFile, options: [.atomic, .completeFileProtection])
    }

    private static func code(_ value: String, _ allowed: [String]) -> String {
        allowed.contains(value) ? value : ""
    }

    private func adopt(_ stored: ProfileSnapshot, sanctuaryEpoch captured: Int? = nil) {
        displayName = stored.displayName
        motivation = stored.motivation
        remindCheckin = stored.remindCheckin
        remindTasks = stored.remindTasks
        remindMinutes = stored.remindMinutes
        arrival = stored.arrival
        ageBand = stored.ageBand
        guardianAck = stored.guardianAck
        struggle = stored.struggle
        lastEpisode = stored.lastEpisode
        urgeTimes = stored.urgeTimes
        triggers = stored.triggers
        aim = stored.aim
        let keepChoice = sanctuaryDirty || (captured != nil && captured != sanctuaryEpoch)
        if !keepChoice {
            let chosen = SanctuaryID(rawValue: stored.sanctuary)
            if let chosen {
                sanctuary = chosen
                AppearanceSettings.live.sanctuary = chosen
            } else {
                sanctuary = AppearanceSettings.live.sanctuary
            }
        }
        saved = stored
        saved.sanctuary = sanctuary.rawValue
    }

    private func currentEmail() -> String? {
        let value = client?.auth.currentUser?.email
        guard let value, !value.isEmpty else { return nil }
        return value
    }

    static func cleanName(_ raw: String) -> String {
        let filtered = raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
        return String(String(String.UnicodeScalarView(filtered)).trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
    }

    static func cleanWhy(_ raw: String) -> String {
        String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(400))
    }
}

private struct ProfileRecord: Decodable {
    let display_name, motivation: String
    let sanctuary_theme: String?
    let remind_checkin, remind_tasks: Bool
    let remind_minutes: Int
    let arrival, age_band, struggle_span, last_episode, aim: String?
    let guardian_ack: Bool?
    let urge_times, urge_triggers: [String]?
}

extension ProfileStore {
    fileprivate func loadProfile(_ client: SupabaseClient) async throws -> ProfileSnapshot {
        do {
            let row: ProfileRecord = try await client.from("profiles")
                .select("display_name,motivation,remind_checkin,remind_tasks,remind_minutes,sanctuary_theme,arrival,age_band,guardian_ack,struggle_span,last_episode,urge_times,urge_triggers,aim")
                .single().execute().value
            return ProfileSnapshot(
                displayName: row.display_name,
                motivation: row.motivation,
                remindCheckin: row.remind_checkin,
                remindTasks: row.remind_tasks,
                remindMinutes: row.remind_minutes,
                sanctuary: row.sanctuary_theme ?? "",
                arrival: row.arrival ?? "",
                ageBand: row.age_band ?? "",
                guardianAck: row.guardian_ack ?? false,
                struggle: row.struggle_span ?? "",
                lastEpisode: row.last_episode ?? "",
                urgeTimes: row.urge_times ?? [],
                triggers: row.urge_triggers ?? [],
                aim: row.aim ?? "")
        } catch {
            struct Legacy: Decodable {
                let display_name, motivation: String
                let remind_checkin, remind_tasks: Bool
                let remind_minutes: Int
            }
            let row: Legacy = try await client.from("profiles")
                .select("display_name,motivation,remind_checkin,remind_tasks,remind_minutes")
                .single().execute().value
            return ProfileSnapshot(
                displayName: row.display_name,
                motivation: row.motivation,
                remindCheckin: row.remind_checkin,
                remindTasks: row.remind_tasks,
                remindMinutes: row.remind_minutes)
        }
    }
}

private struct ProfileID: Decodable { let id: UUID }
private enum ProfileSaveError: Error { case signedOut, notSaved }
