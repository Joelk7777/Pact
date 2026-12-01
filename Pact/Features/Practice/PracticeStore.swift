import SwiftUI
import Supabase

struct PracticeActivity: Identifiable {
    let id, title, icon: String
    /// Today's three assigned tasks from `DailyTaskStore`.
    @MainActor static var daily: [PracticeActivity] { DailyTaskRegistry.shared.store?.tasks.map(Self.init) ?? [] }
    static let catalog = [Self(id:"checkin",title:"Daily check-in",icon:"sunrise"),Self(id:"walk",title:"Take a short walk",icon:"figure.walk"),Self(id:"mindful",title:"Pause for mindfulness",icon:"wind"),Self(id:"reflect",title:"Make time to reflect",icon:"pencil.line"),Self(id:"routine",title:"Keep a healthy routine",icon:"leaf")] + TaskLibrary.all.map(Self.init)
}

struct PracticeState: Decodable {
    struct Entry: Codable {
        let day,note,outcome: String
        var reflection: String? = nil
        var isEmpty: Bool { note.isEmpty && outcome == "unknown" }
    }
    struct Mark: Decodable { let day,activity: String }
    let today,zone,goal,reset,start: String
    let target,streak,goalDays,coins,progress: Int
    /// Longest run of confirmed commitment days. Missed days are not relapses.
    let longest,milestone,remaining,confirmed,window: Int
    let motivation: String
    let partner: String?
    let done: [String]
    /// Lifetime completed daily tasks. Nil when this server build does not send the count.
    let tasksCompleted: Int?
    /// Days in the window with a kept commitment or a setback. Open days stay out.
    let reported: Int?
    var longestStreak: Int { longest }
    @MainActor var dailyCount: Int { DailyTaskRegistry.shared.store?.doneCount ?? 0 }
    var consistency: Int {
        guard window > 0 else { return 0 }
        return Int((Double(confirmed) / Double(window) * 100).rounded())
    }
    /// Share of reported days that met the goal. Nil when no day in the window was reported.
    var reportedConsistency: Int? {
        guard let reported, reported > 0 else { return nil }
        return Int((Double(confirmed) / Double(reported) * 100).rounded())
    }
    let todayEntry: Entry?
    let entries: [Entry]
    let marks: [Mark]

    private enum CodingKeys: String, CodingKey {
        case today, zone, goal, reset, start, target, streak, goalDays, coins, progress
        case longest, milestone, remaining, confirmed, window, motivation, partner, done
        case todayEntry, entries, marks, tasksCompleted, reported
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        today = try c.decode(String.self, forKey: .today)
        zone = try c.decode(String.self, forKey: .zone)
        goal = try c.decode(String.self, forKey: .goal)
        reset = try c.decode(String.self, forKey: .reset)
        start = try c.decode(String.self, forKey: .start)
        target = try c.decode(Int.self, forKey: .target)
        streak = try c.decode(Int.self, forKey: .streak)
        goalDays = try c.decode(Int.self, forKey: .goalDays)
        coins = try c.decode(Int.self, forKey: .coins)
        progress = try c.decode(Int.self, forKey: .progress)
        longest = try c.decode(Int.self, forKey: .longest)
        milestone = try c.decode(Int.self, forKey: .milestone)
        remaining = try c.decode(Int.self, forKey: .remaining)
        confirmed = try c.decode(Int.self, forKey: .confirmed)
        window = try c.decode(Int.self, forKey: .window)
        motivation = try c.decode(String.self, forKey: .motivation)
        partner = try c.decodeIfPresent(String.self, forKey: .partner)
        done = try c.decode([String].self, forKey: .done)
        todayEntry = try c.decodeIfPresent(Entry.self, forKey: .todayEntry)
        entries = try c.decode([Entry].self, forKey: .entries)
        marks = try c.decode([Mark].self, forKey: .marks)
        tasksCompleted = try c.decodeIfPresent(Int.self, forKey: .tasksCompleted)
        reported = try c.decodeIfPresent(Int.self, forKey: .reported)
    }
}

enum DayStanding {
    case success, relapse, open
    static func classify(checkedIn: Bool, outcome: String?) -> Self {
        if outcome == "setback" { return .relapse }
        if checkedIn { return .success }
        return .open
    }
}

enum PracticeDay {
    static let calendar: Calendar = {
        var c = Calendar(identifier:.gregorian); c.timeZone = TimeZone(secondsFromGMT:0)!; c.firstWeekday = 2; return c
    }()
    static let formatter: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier:"en_US_POSIX"); f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"; return f
    }()
    static func monthName(_ date:Date) -> String {
        var format = Date.FormatStyle.dateTime.month(.wide).year()
        format.timeZone = calendar.timeZone
        return date.formatted(format)
    }
    static func key(_ date:Date) -> String { formatter.string(from:date) }
    static func date(_ key:String) -> Date { formatter.date(from:key) ?? Date() }
    static func localKey(_ date:Date) -> String {
        let c = Calendar.current.dateComponents([.year,.month,.day],from:date)
        return String(format:"%04d-%02d-%02d",c.year ?? 0,c.month ?? 0,c.day ?? 0)
    }
    static func long(_ key:String) -> String {
        var format = Date.FormatStyle.dateTime.weekday(.wide).month(.wide).day()
        format.timeZone = calendar.timeZone
        return date(key).formatted(format)
    }
}

@MainActor @Observable final class PracticeStore {
    var state: PracticeState?
    var month: String?
    var error: String?
    var busy = false
    var preview = false
    private(set) var previewEntries = [String: PracticeState.Entry]()
    private var client: SupabaseClient?
    private var generation = 0
    private var confirmedCheckIns: [String: DayStanding] = [:]
    static let previewFile = URL.applicationSupportDirectory.appending(path:"practice-preview-notes.json")
    var today: String { state?.today ?? PracticeDay.localKey(.now) }
    let tasks = DailyTaskStore()
    func configure(_ journey: Journey) {
        client = journey.client
        preview = journey.preview
        tasks.configure(client: journey.client, preview: journey.preview, owner: journey.recordingOwner)
        if preview, previewEntries.isEmpty, let data = try? Data(contentsOf:Self.previewFile) {
            previewEntries = (try? JSONDecoder().decode([String: PracticeState.Entry].self,from:data)) ?? [:]
        }
    }
    func entry(on day:String) -> PracticeState.Entry? {
        let found = rawEntry(on: day)
        return found?.isEmpty == false ? found : nil
    }
    func rawEntry(on day: String) -> PracticeState.Entry? {
        if preview { return previewEntries[day] }
        if let entry = state?.entries.first(where: { $0.day == day }) { return entry }
        if state?.todayEntry?.day == day { return state?.todayEntry }
        return nil
    }
    func outcome(on day: String) -> String? { rawEntry(on: day)?.outcome }
    func note(on day: String) -> String { rawEntry(on: day)?.note ?? "" }
    /// Matches `practice_state`: a relapse wins over a check-in, and a day with neither is unconfirmed.
    func standing(on day: String) -> DayStanding {
        let server = DayStanding.classify(checkedIn: activities(on: day).contains("checkin"), outcome: outcome(on: day))
        return server == .open ? confirmedCheckIns[day] ?? .open : server
    }
    func checkIn(day: String, kept: Bool, reflection: String, request: UUID) async -> Bool? {
        guard !busy, !preview, let client, state != nil else { return nil }
        struct Input: Encodable { let entry_day: String; let kept: Bool; let reflection: String; let request_key: UUID }
        busy = true
        defer { busy = false }
        do {
            let confirmed: Bool = try await client.rpc("confirm_daily_checkin", params: Input(entry_day: day, kept: kept, reflection: reflection, request_key: request)).execute().value
            // The save is confirmed even if the following history refresh loses connectivity.
            confirmedCheckIns[day] = confirmed ? .success : .relapse
            await refresh()
            return confirmed
        } catch {
            self.error = "Couldn’t confirm your check-in. Please retry."
            return nil
        }
    }
    func saveNote(day: String, note: String) async -> Bool {
        guard note.count <= 4000 else { return false }
        if preview {
            var next = previewEntries
            next[day] = .init(day: day, note: note, outcome: "unknown")
            return persistPreview(next)
        }
        guard !busy, let client, state != nil else { return false }
        busy = true
        defer { busy = false }
        do {
            try await client.rpc("save_day_note", params: ["entry_day": day, "journal": note]).execute()
            await refresh()
            return true
        } catch {
            self.error = "Couldn’t save your note. Please retry."
            return false
        }
    }
    func completeTask(_ id: String) async -> Bool {
        await setTask(id, done: true)
    }
    func setTask(_ id: String, done: Bool) async -> Bool {
        let ok = done ? await tasks.complete(id) : await tasks.reopen(id)
        if ok { await refresh() }
        return ok
    }
    func submitTaskVideo(_ id: String) async -> Bool {
        let ok = await tasks.submitVideo(id)
        if ok { await refresh() }
        return ok
    }
    func activities(on day:String) -> Set<String> {
        var done = Set(state?.marks.filter { $0.day == day }.map(\.activity) ?? [])
        if day == today { done.formUnion(state?.done ?? []) }
        return done
    }
    /// Clearing a Calendar note preserves the check-in and reflection.
    func deleteEntry(day: String) async -> Bool {
        await saveNote(day: day, note: "")
    }
    private func persistPreview(_ next:[String: PracticeState.Entry]) -> Bool {
        do {
            try FileManager.default.createDirectory(at:Self.previewFile.deletingLastPathComponent(),withIntermediateDirectories:true)
            try JSONEncoder().encode(next).write(to:Self.previewFile,options:[.atomic,.completeFileProtection])
            previewEntries = next
            return true
        } catch {
            self.error = "Couldn’t save this preview note on your iPhone."
            return false
        }
    }
    func refresh() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-sampleHome") {
            preview = false
            let today = PracticeDay.localKey(.now)
            let json = """
            {"today":"\(today)","zone":"America/New_York","goal":"abstinence","reset":"2026-11-25T05:00:00Z","start":"2026-11-01","target":7,"streak":2,"goalDays":2,"coins":40,"progress":12,"longest":14,"milestone":7,"remaining":5,"confirmed":8,"window":30,"reported":10,"motivation":"","partner":null,"tasksCompleted":37,"done":[],"todayEntry":null,"entries":[],"marks":[]}
            """
            state = try? JSONDecoder().decode(PracticeState.self, from: Data(json.utf8))
            error = nil
            await tasks.refresh(today: today)
            return
        }
        #endif
        await tasks.refresh(today: today)
        guard !preview, let client else { return }
        generation += 1
        let current = generation
        do {
            let next: PracticeState = try await client.rpc("practice_state",params: month.map { ["month_day":$0] } ?? [:]).execute().value
            if current == generation { state = next; error = nil }
        } catch { if current == generation && !Task.isCancelled { self.error = "Couldn’t refresh your practice. Try again." } }
    }
    func save(_ activity:String, day:String, request:UUID, note:String? = nil, outcome:String? = nil) async -> Bool {
        guard !busy, !preview, let client, state != nil else { return false }
        struct Input: Encodable { let activity_key,entry_day:String; let request_key:UUID; let journal,behavior:String? }
        busy = true; defer { busy = false }
        do {
            try await client.rpc("practice_save",params:Input(activity_key:activity,entry_day:day,request_key:request,journal:note,behavior:outcome)).execute()
            await refresh()
            return true
        } catch {
            await refresh()
            self.error = "Couldn’t confirm this save. Check your connection and the account day, then retry."
            return false
        }
    }
    var status: String? { preview ? error ?? "Account preview · sign in to save activity" : error }
    static let chapters = [(0,"The Threshold"),(12,"First light"),(32,"The clearing")]
    var chapter: (Int,String) { Self.chapters.last { $0.0 <= (state?.progress ?? 0) }! }
}
