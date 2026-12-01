import AVKit
import Supabase
import SwiftUI
import UniformTypeIdentifiers

enum TaskClips {
  static func folder(_ owner: String) -> URL {
    URL.applicationSupportDirectory.appending(path: "PrivateTaskVideos").appending(path: owner)
  }
  static func url(_ owner: String, day: String, activity: String) -> URL {
    folder(owner).appending(path: "\(day)_\(activity).mov")
  }
  static func save(_ source: URL, to destination: URL) throws {
    let fm = FileManager.default
    var directory = destination.deletingLastPathComponent()
    try fm.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.protectionKey: FileProtectionType.complete])
    var flags = URLResourceValues()
    flags.isExcludedFromBackup = true
    try directory.setResourceValues(flags)
    let staged = directory.appending(path: UUID().uuidString + ".tmp")
    defer { try? fm.removeItem(at: staged) }
    try fm.copyItem(at: source, to: staged)
    try fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: staged.path)
    if fm.fileExists(atPath: destination.path) {
      _ = try fm.replaceItemAt(destination, withItemAt: staged)
    } else {
      try fm.moveItem(at: staged, to: destination)
    }
  }
  static func clear(_ owner: String) throws {
    let path = folder(owner)
    if FileManager.default.fileExists(atPath: path.path) {
      try FileManager.default.removeItem(at: path)
    }
  }
}

private struct CameraCapture: UIViewControllerRepresentable {
  var finish: (URL?) -> Void
  func makeCoordinator() -> Coordinator { Coordinator(finish) }
  final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate
  {
    let finish: (URL?) -> Void
    init(_ finish: @escaping (URL?) -> Void) { self.finish = finish }
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { finish(nil) }
    func imagePickerController(
      _ picker: UIImagePickerController,
      didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) { finish(info[.mediaURL] as? URL) }
  }
  func makeUIViewController(context: Context) -> UIImagePickerController {
    let picker = UIImagePickerController()
    picker.sourceType = .camera
    picker.mediaTypes = [UTType.movie.identifier]
    picker.cameraCaptureMode = .video
    if UIImagePickerController.isCameraDeviceAvailable(.front) { picker.cameraDevice = .front }
    picker.videoQuality = .typeMedium
    picker.videoMaximumDuration = 60
    picker.delegate = context.coordinator
    return picker
  }
  func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
}

private struct ClipPlayer: View {
  @State private var player: AVPlayer
  init(url: URL) { _player = State(initialValue: AVPlayer(url: url)) }
  var body: some View {
    VideoPlayer(player: player).aspectRatio(3 / 4, contentMode: .fit)
      .frame(maxWidth: 420).frame(maxWidth: .infinity)
      .onDisappear { player.pause() }
  }
}

struct TaskDetail: View {
  let task: DailyTask
  var record = false
  @Environment(PracticeStore.self) var store
  @Environment(\.dismiss) var dismiss
  @State private var camera = false
  @State private var hasClip = false
  @State private var revision = UUID()
  @State private var message: String?
  @State private var settings = false
  @State private var deleting = false
  @State private var swapping = false
  @State private var working = false
  @State private var celebration: PactCelebration?

  private var tasks: DailyTaskStore { store.tasks }
  private var assigned: Bool { tasks.isAssigned(task.id) }
  private var done: Bool { tasks.isDone(task.id) }
  private var uploaded: Bool { tasks.hasUploadedVideo(task.id) }
  private var clip: URL? { assigned ? tasks.localClip(task.id) : nil }
  private var locked: Bool { working || tasks.busy || store.busy }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          HStack(spacing: 12) {
            Image(systemName: task.icon).font(.system(size: 23, weight: .medium)).foregroundStyle(Ink.mint)
              .frame(width: 54, height: 54).background(Ink.mint.opacity(0.12), in: Circle())
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
              SectionCaption(text: "\(task.category.title) · \(task.duration)")
              if assigned && !done {
                Label {
                  Text(tasks.preview ? "5 coins · 10 with video when signed in" : "5 coins · 10 with video")
                } icon: {
                  Image("PactToken").resizable().scaledToFit().frame(width: 14, height: 14)
                    .accessibilityHidden(true)
                }
                .font(.caption)
                .foregroundStyle(PactPalette.amber)
              }
            }
          }
          Text(task.title).font(.largeTitle).fontDesign(.serif).fixedSize(horizontal: false, vertical: true)
          Text(task.instructions).font(.body).foregroundStyle(Ink.text).fixedSize(horizontal: false, vertical: true)
          if let gentler = task.gentler {
            VStack(alignment: .leading, spacing: 6) {
              Label("Gentler option", systemImage: "hand.raised").font(.subheadline.weight(.semibold)).foregroundStyle(Ink.mint)
              Text(gentler).font(.callout).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.card, in: RoundedRectangle(cornerRadius: 18))
          }
          if assigned { assignedActions } else { libraryActions }
          if let message = message ?? tasks.error {
            VStack(alignment: .leading, spacing: 6) {
              Text(message).font(.footnote).foregroundStyle(Ink.muted)
              if settings {
                Link("Open Settings", destination: URL(string: UIApplication.openSettingsURLString)!).font(.footnote)
              }
            }
          }
        }
        .padding(24)
        .frame(maxWidth: 640).frame(maxWidth: .infinity)
        .pactEntrance()
      }
      .pactCelebration($celebration)
      .background(PactAtmosphere())
      .toolbar { Button("Done") { dismiss() } }
    }
    .onAppear { reloadClip() }
    .task {
      if record && assigned && !done && !uploaded && !hasClip { await startRecording() }
    }
    .confirmationDialog("Delete this video?", isPresented: $deleting, titleVisibility: .visible) {
      Button("Delete video", role: .destructive) { Task { await deleteVideo() } }
    } message: {
      Text(done ? "Your completion and coins stay. The video can’t be submitted again." : "You can record a new one before completing.")
    }
    .confirmationDialog("Swap this task?", isPresented: $swapping, titleVisibility: .visible) {
      Button("Swap for today") { Task { await swap(forever: false) } }
      Button("Swap and don’t suggest again") { Task { await swap(forever: true) } }
    } message: {
      Text("\(tasks.swapsLeft) swaps left today.")
    }
    .fullScreenCover(isPresented: $camera) {
      CameraCapture { source in
        defer { camera = false }
        guard let source, let clip else { return }
        defer { try? FileManager.default.removeItem(at: source) }
        do {
          try TaskClips.save(source, to: clip)
          revision = UUID()
          hasClip = true
          message = nil
        } catch { message = "Couldn’t save your video. Check the available space and try again." }
      }.ignoresSafeArea()
    }
  }

  @ViewBuilder private var assignedActions: some View {
    if done {
      Button { Task { await reopen() } } label: {
        HStack(spacing: 10) {
          Label(completedText, systemImage: "checkmark.circle.fill")
          Spacer(minLength: 8)
          Image(systemName: "arrow.uturn.backward")
            .accessibilityHidden(true)
        }
        .font(.headline)
        .foregroundStyle(Ink.mint)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(Ink.mint.opacity(0.1), in: Capsule())
        .contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .disabled(locked)
      .opacity(locked ? 0.6 : 1)
      .accessibilityLabel("Mark not done")
      .accessibilityValue(completedText)
    } else if !hasClip && !uploaded {
      primary(tasks.preview ? "Mark complete" : "Mark complete · +5 coins", icon: "checkmark") {
        await finish(video: false)
      }
    }
    if !done || hasClip || uploaded { recordingPanel }
    if !done {
      Button { swapping = true } label: {
        Label("Can’t do this one? Swap it", systemImage: "arrow.triangle.2.circlepath")
          .font(.subheadline).frame(minHeight: 44)
      }
      .tint(Ink.muted)
      .disabled(locked || tasks.swapsLeft <= 0)
    }
  }

  @ViewBuilder private var libraryActions: some View {
    Text("This isn’t one of today’s three, so it won’t earn coins. You can still try it now.")
      .font(.callout).foregroundStyle(Ink.muted)
    Toggle("Don’t suggest this task", isOn: Binding(
      get: { tasks.avoided.contains(task.id) },
      set: { tasks.setAvoided(task.id, $0) }))
      .tint(Ink.mint)
    Text("Applies to future days. Today’s tasks stay as they are.").font(.caption).foregroundStyle(Ink.muted)
  }

  private var recordingPanel: some View {
    PactPanel {
      VStack(alignment: .leading, spacing: 14) {
        Label("Optional private video", systemImage: "lock.fill").font(.headline)
        Text(recordingNote).font(.callout).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
        if hasClip, let clip {
          ClipPlayer(url: clip).id(revision).clipShape(RoundedRectangle(cornerRadius: 18))
        } else if uploaded {
          Label("Uploaded privately to your account", systemImage: "icloud.and.arrow.up").font(.subheadline).foregroundStyle(Ink.mint)
        }
        if !done {
          if hasClip || uploaded {
            primary(tasks.preview ? "Save video & complete" : "Submit video & complete · +10", icon: "arrow.up.circle.fill") {
              await finish(video: true)
            }
            if hasClip && !uploaded {
              secondary("Record again", icon: "video.fill") { await startRecording() }
            }
            Button("Complete without video") { Task { await finish(video: false) } }
              .font(.subheadline).tint(Ink.muted).disabled(locked)
          } else {
            secondary("Record myself", icon: "video.fill") { await startRecording() }
          }
        }
        if hasClip || uploaded {
          Button("Delete video", role: .destructive) { deleting = true }.font(.subheadline).disabled(locked)
        }
        if working { ProgressView("Saving…") }
      }
    }
  }

  private var completedText: String {
    guard let coins = tasks.coins(task.id), coins > 0 else { return "Completed today" }
    return "Completed · +\(coins) coins"
  }

  private var recordingNote: String {
    if tasks.preview {
      return "Record up to 60 seconds of yourself doing this. In preview the video stays on this iPhone and earns no coins."
    }
    return "Record up to 60 seconds of yourself doing this. Only you can see it, and you can delete it anytime. Submitting with a video earns 10 coins instead of 5. Pact doesn’t review or verify videos."
  }

  private func primary(_ title: String, icon: String, action: @escaping () async -> Void) -> some View {
    Button { Task { await action() } } label: {
      Label(title, systemImage: icon).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
        .foregroundStyle(Ink.night).background(Ink.mint, in: Capsule())
    }
    .buttonStyle(.plain).disabled(locked).opacity(locked ? 0.6 : 1)
  }

  private func secondary(_ title: String, icon: String, action: @escaping () async -> Void) -> some View {
    Button { Task { await action() } } label: {
      Label(title, systemImage: icon).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
        .foregroundStyle(Ink.text).background(Ink.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
    }
    .buttonStyle(.plain).disabled(locked)
  }

  private func reloadClip() {
    hasClip = clip.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
  }

  private func reopen() async {
    guard !locked, done else { return }
    working = true
    defer { working = false }
    message = nil
    if await store.setTask(task.id, done: false) == false {
      message = tasks.error ?? "Couldn’t uncheck this task. Try again."
    }
  }

  private func finish(video: Bool) async {
    guard !locked, !done else { return }
    working = true
    defer { working = false }
    message = nil
    let ok = video ? await store.submitTaskVideo(task.id) : await store.completeTask(task.id)
    if ok {
      if let coins = tasks.coins(task.id), coins > 0 {
        celebration = .coins(coins)
      } else {
        UIAccessibility.post(notification: .announcement, argument: completedText)
      }
    }
  }

  private func swap(forever: Bool) async {
    working = true
    defer { working = false }
    if await tasks.swap(task.id, avoidFromNowOn: forever) {
      if let clip { try? FileManager.default.removeItem(at: clip) }
      dismiss()
    }
  }

  private func deleteVideo() async {
    guard let day = tasks.plan?.day else { return }
    working = true
    defer { working = false }
    if await tasks.deleteVideo(task.id, day: day) { message = "Video deleted." }
    reloadClip()
  }

  private func startRecording() async {
    settings = false
    guard clip != nil else {
      message = "Sign in or open the preview before recording."
      return
    }
    guard UIImagePickerController.isSourceTypeAvailable(.camera),
      UIImagePickerController.availableMediaTypes(for: .camera)?.contains(UTType.movie.identifier)
        == true
    else {
      message = "Video recording needs an iPhone with a camera. You can still complete the task without one."
      return
    }
    guard await AVCaptureDevice.requestAccess(for: .video),
      await AVCaptureDevice.requestAccess(for: .audio)
    else {
      message = "Allow camera and microphone access in Settings to record. Recording is optional."
      settings = true
      return
    }
    camera = true
  }
}

struct RecordingLibrary: View {
  let owner: String?
  var day: String? = nil
  var activity: String? = nil
  @Environment(Journey.self) private var journey
  @State private var clips = [Clip]()
  @State private var failure: String?
  @State private var loading = false

  struct Clip: Identifiable, Hashable {
    let name: String
    var local: URL?
    var remote: String?
    var id: String { name }
    var day: String { String(name.prefix(10)) }
    var title: String {
      let key = String(name.dropFirst(11).dropLast(4))
      return PracticeActivity.catalog.first { $0.id == key }?.title ?? "Task video"
    }
  }

  var body: some View {
    Group {
      if owner == nil {
        Text("Sign in to see recordings saved for your account.")
          .foregroundStyle(Ink.muted).padding(24)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      } else {
        List {
          if clips.isEmpty && !loading {
            Text(journey.preview
                 ? "Videos you record for a daily task appear here. In preview they stay on this iPhone."
                 : "No recording for this task.")
              .foregroundStyle(Ink.muted).listRowBackground(Ink.surface)
          }
          ForEach(clips) { clip in
            NavigationLink {
              ClipScreen(clip: clip)
            } label: {
              VStack(alignment: .leading, spacing: 2) {
                Text(clip.title)
                Text(clip.remote == nil ? "\(clip.day) · on this iPhone" : "\(clip.day) · uploaded privately")
                  .font(.caption).foregroundStyle(Ink.muted)
              }
            }
            .listRowBackground(Ink.surface)
          }.onDelete { offsets in
            let doomed = offsets.map { clips[$0] }
            Task { await delete(doomed) }
          }
          if loading { ProgressView().listRowBackground(Ink.surface) }
          if let failure { Text(failure).listRowBackground(Ink.surface) }
        }
        .scrollContentBackground(.hidden)
      }
    }
    .background(Ink.night.ignoresSafeArea())
    .navigationTitle("Private recordings")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.visible, for: .navigationBar)
    .toolbarBackground(Ink.night, for: .navigationBar)
    .toolbarBackground(.visible, for: .navigationBar)
    .task { await reload() }
  }

  private var uid: UUID? { journey.preview ? nil : journey.client?.auth.currentUser?.id }

  private func reload() async {
    guard let owner else { clips = []; return }
    var found = [String: Clip]()
    let folder = TaskClips.folder(owner)
    for url in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    where url.pathExtension == "mov" {
      found[url.lastPathComponent] = Clip(name: url.lastPathComponent, local: url)
    }
    if let client = journey.client, let uid {
      loading = true
      defer { loading = false }
      let prefix = uid.uuidString.lowercased()
      do {
        let objects = try await client.storage.from(DailyTaskStore.bucket).list(path: prefix)
        for object in objects where object.name.hasSuffix(".mov") {
          found[object.name, default: Clip(name: object.name)].remote = "\(prefix)/\(object.name)"
        }
        failure = nil
      } catch { failure = "Couldn’t load uploaded videos. Pull to retry later." }
    }
    clips = found.values.filter { clip in
      (day == nil || clip.day == day) && (activity == nil || clip.name == "\(clip.day)_\(activity!).mov")
    }.sorted { $0.name > $1.name }
  }

  private func delete(_ doomed: [Clip]) async {
    for clip in doomed {
      do {
        if let remote = clip.remote, let client = journey.client {
          _ = try await client.storage.from(DailyTaskStore.bucket).remove(paths: [remote])
        }
        if let local = clip.local { try FileManager.default.removeItem(at: local) }
        clips.removeAll { $0 == clip }
      } catch { failure = "Couldn’t delete this video. Try again when connected." }
    }
  }
}

private struct ClipScreen: View {
  let clip: RecordingLibrary.Clip
  @Environment(Journey.self) private var journey
  @State private var url: URL?
  @State private var failure: String?
  var body: some View {
    VStack(spacing: 16) {
      if let url { ClipPlayer(url: url) }
      else if let failure { Text(failure).foregroundStyle(Ink.muted) }
      else { ProgressView() }
      Spacer()
    }
    .padding(20)
    .background(Ink.night.ignoresSafeArea())
    .navigationTitle(clip.title)
    .navigationBarTitleDisplayMode(.inline)
    .task {
      if let local = clip.local { url = local; return }
      guard let remote = clip.remote, let client = journey.client else { return }
      do {
        url = try await client.storage.from(DailyTaskStore.bucket).createSignedURL(path: remote, expiresIn: 600)
      } catch { failure = "Couldn’t open this video." }
    }
  }
}
