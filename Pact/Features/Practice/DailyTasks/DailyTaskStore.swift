import Foundation
import Supabase

struct DailyPlan: Codable, Equatable {
    struct Done: Codable, Equatable { let task: String; let coins: Int }
    var day: String
    var tasks: [String]
    var swaps: Int
    var done: [Done]
    var videos: [String]
    static let swapLimit = 6
}

extension PracticeActivity {
    init(_ task: DailyTask) { self.init(id: task.id, title: task.title, icon: task.icon) }
}

/// Lets screens that only know `PracticeActivity.daily` read today's assigned tasks.
@MainActor @Observable final class DailyTaskRegistry {
    static let shared = DailyTaskRegistry()
    var store: DailyTaskStore?
}

/// Today's three tasks. Signed-in plans, completions and coins live on the server (`daily_tasks`);
/// the account-free preview keeps a plan in the preview recording folder, which is cleared on leaving preview.
@MainActor @Observable final class DailyTaskStore {
    static let bucket = "task-videos"
    private(set) var plan: DailyPlan?
    private(set) var busy = false
    private(set) var preview = false
    private(set) var avoided = Set<String>()
    var error: String?
    private var client: SupabaseClient?
    private(set) var owner: String?
    private var requests = [String: UUID]()
    private var generation = 0

    var tasks: [DailyTask] { Array((plan?.tasks.compactMap(TaskLibrary.task) ?? []).prefix(3)) }
    var doneCount: Int { tasks.filter { isDone($0.id) }.count }
    var swapsLeft: Int { DailyPlan.swapLimit - (plan?.swaps ?? 0) }
    func isAssigned(_ id: String) -> Bool { plan?.tasks.contains(id) == true }
    func isDone(_ id: String) -> Bool { plan?.done.contains { $0.task == id } == true }
    func coins(_ id: String) -> Int? { plan?.done.first { $0.task == id }?.coins }
    func hasUploadedVideo(_ id: String) -> Bool { plan?.videos.contains(id) == true }

    func configure(client: SupabaseClient?, preview: Bool, owner: String?) {
        if owner != self.owner || preview != self.preview {
            plan = nil
            requests = [:]
            avoided = Self.loadAvoided(owner)
        }
        self.client = client
        self.preview = preview
        self.owner = owner
        DailyTaskRegistry.shared.store = self
    }

    func localClip(_ id: String, day: String? = nil) -> URL? {
        guard let owner, let day = day ?? plan?.day else { return nil }
        return TaskClips.url(owner, day: day, activity: id)
    }

    func refresh(today: String) async {
        if preview { loadPreview(today); return }
        guard let client else { return }
        generation += 1
        let current = generation
        struct Input: Encodable { let avoid: [String] }
        do {
            let next: DailyPlan = try await client.rpc("daily_tasks", params: Input(avoid: avoided.sorted())).execute().value
            if current == generation { plan = next; error = nil }
        } catch {
            if current == generation && !Task.isCancelled { self.error = "Couldn’t load today’s tasks. Check your connection and retry." }
        }
    }

    func complete(_ id: String) async -> Bool {
        guard !busy, isAssigned(id) else { return false }
        if isDone(id) { return true }
        if preview {
            guard var next = plan else { return false }
            next.done.append(.init(task: id, coins: 0))
            return savePreview(next)
        }
        guard let client else { return false }
        busy = true; defer { busy = false }
        let request = requests[id] ?? UUID()
        requests[id] = request
        struct Input: Encodable { let task_key: String; let request_key: UUID }
        do {
            plan = try await client.rpc("complete_daily_task", params: Input(task_key: id, request_key: request)).execute().value
            requests[id] = nil
            error = nil
            return true
        } catch {
            self.error = "Couldn’t confirm this task. Check your connection, then retry."
            return false
        }
    }

    func reopen(_ id: String) async -> Bool {
        guard !busy, isAssigned(id) else { return false }
        if !isDone(id) { return true }
        if preview {
            guard var next = plan else { return false }
            next.done.removeAll { $0.task == id }
            return savePreview(next)
        }
        guard let client else { return false }
        busy = true; defer { busy = false }
        struct Input: Encodable { let task_key: String }
        do {
            plan = try await client.rpc("reopen_daily_task", params: Input(task_key: id)).execute().value
            requests[id] = nil
            error = nil
            return true
        } catch {
            self.error = "Couldn’t uncheck this task. Check your connection, then retry."
            return false
        }
    }

    func swap(_ id: String, avoidFromNowOn: Bool) async -> Bool {
        guard !busy, isAssigned(id), !isDone(id), swapsLeft > 0 else { return false }
        if avoidFromNowOn {
            avoided.insert(id)
            Self.saveAvoided(avoided, owner)
        }
        if preview {
            guard var next = plan else { return false }
            let kept = next.tasks.filter { $0 != id }.compactMap(TaskLibrary.task).map(\.category)
            let candidates = TaskLibrary.all.filter { !next.tasks.contains($0.id) && !avoided.contains($0.id) }
            guard let replacement = candidates.first(where: { !kept.contains($0.category) }) ?? candidates.first else { return false }
            next.tasks = next.tasks.map { $0 == id ? replacement.id : $0 }
            next.swaps += 1
            return savePreview(next)
        }
        guard let client else { return false }
        busy = true; defer { busy = false }
        struct Input: Encodable { let task_key: String; let avoid: [String] }
        do {
            plan = try await client.rpc("swap_daily_task", params: Input(task_key: id, avoid: avoided.sorted())).execute().value
            error = nil
            return true
        } catch {
            self.error = "Couldn’t swap this task. Retry in a moment."
            return false
        }
    }

    func setAvoided(_ id: String, _ avoid: Bool) {
        if avoid { avoided.insert(id) } else { avoided.remove(id) }
        Self.saveAvoided(avoided, owner)
    }

    /// Uploads the local clip for an open task, then completes it. The server awards the video rate
    /// only when the stored object exists at completion time.
    func submitVideo(_ id: String) async -> Bool {
        guard !busy, isAssigned(id), !isDone(id), let day = plan?.day, let clip = localClip(id) else { return false }
        if preview { return await complete(id) }
        guard let client, let uid = client.auth.currentUser?.id else { return false }
        if !hasUploadedVideo(id) {
            busy = true
            do {
                _ = try await client.storage.from(Self.bucket).upload(
                    Self.remotePath(uid, day: day, task: id), fileURL: clip,
                    options: FileOptions(contentType: "video/quicktime", upsert: false))
                busy = false
            } catch {
                busy = false
                self.error = "Couldn’t upload your video. It’s still on this iPhone. Retry, or complete without it."
                return false
            }
        }
        return await complete(id)
    }

    func deleteVideo(_ id: String, day: String) async -> Bool {
        if let clip = localClip(id, day: day) { try? FileManager.default.removeItem(at: clip) }
        guard !preview, let client, let uid = client.auth.currentUser?.id else { return true }
        do {
            _ = try await client.storage.from(Self.bucket).remove(paths: [Self.remotePath(uid, day: day, task: id)])
            if plan?.day == day { plan?.videos.removeAll { $0 == id } }
            return true
        } catch {
            self.error = "Couldn’t delete the uploaded copy. Retry when connected."
            return false
        }
    }

    static func remotePath(_ uid: UUID, day: String, task: String) -> String {
        "\(uid.uuidString.lowercased())/\(day)_\(task).mov"
    }

    private func loadPreview(_ today: String) {
        if let plan, plan.day == today { return }
        if let data = try? Data(contentsOf: previewFile(today)), let saved = try? JSONDecoder().decode(DailyPlan.self, from: data) {
            plan = saved
        } else {
            plan = DailyPlan(day: today, tasks: TaskLibrary.previewPlan(day: today, avoid: avoided), swaps: 0, done: [], videos: [])
            _ = savePreview(plan!)
        }
    }

    private func savePreview(_ next: DailyPlan) -> Bool {
        do {
            let file = previewFile(next.day)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: file, options: [.atomic, .completeFileProtection])
            plan = next
            return true
        } catch {
            self.error = "Couldn’t save preview progress on this iPhone."
            return false
        }
    }

    private func previewFile(_ day: String) -> URL { TaskClips.folder("preview").appending(path: "plan-\(day).json") }

    private static func avoidFile(_ owner: String?) -> URL? {
        owner.map { TaskClips.folder($0).appending(path: "avoided-tasks.json") }
    }
    private static func loadAvoided(_ owner: String?) -> Set<String> {
        guard let file = avoidFile(owner), let data = try? Data(contentsOf: file),
              let ids = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return Set(ids.filter { TaskLibrary.task($0) != nil })
    }
    private static func saveAvoided(_ ids: Set<String>, _ owner: String?) {
        guard let file = avoidFile(owner) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(ids.sorted()).write(to: file, options: [.atomic, .completeFileProtection])
    }
}
