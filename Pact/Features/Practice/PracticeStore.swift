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
    var longestStreak: Int { longest }
    @MainActor var dailyCount: Int { DailyTaskRegistry.shared.store?.doneCount ?? 0 }
    var consistency: Int {
        guard window > 0 else { return 0 }
        return Int((Double(confirmed) / Double(window) * 100).rounded())
    }
    let todayEntry: Entry?
    let entries: [Entry]
    let marks: [Mark]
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
        DayStanding.classify(checkedIn: activities(on: day).contains("checkin"), outcome: outcome(on: day))
    }
    func commit(kept: Bool) async -> Bool {
        let text = note(on: today)
        if kept { return await save("checkin", day: today, request: UUID(), note: text, outcome: "aligned") }
        return await save("journal", day: today, request: UUID(), note: text, outcome: "setback")
    }
    func completeTask(_ id: String) async -> Bool {
        let ok = await tasks.complete(id)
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
    /// Past days save as `journal`, which upserts the single daily row and never awards coins.
    func saveEntry(day:String, request:UUID, note:String, outcome:String, checkin:Bool) async -> Bool {
        guard preview else { return await save(checkin ? "checkin":"journal",day:day,request:request,note:note,outcome:outcome) }
        var next = previewEntries
        next[day] = .init(day:day,note:note,outcome:outcome)
        return persistPreview(next)
    }
    /// The server keeps one row per day, so deleting clears that row's note and reflection.
    func deleteEntry(day:String) async -> Bool {
        guard preview else { return await save("journal",day:day,request:UUID(),note:"",outcome:"unknown") }
        var next = previewEntries
        next[day] = nil
        return persistPreview(next)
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
