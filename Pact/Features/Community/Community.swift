import Supabase
import SwiftUI

struct Contact: Decodable, Identifiable { let id, state: String }
struct Room: Decodable, Identifiable {
  let id: UUID
  let title: String
  let group, owner, unread: Bool
  let preview: String?
  let time: Date?
}
struct Inbox: Decodable {
  let identity: String
  let enabled: Bool
  let people: [Contact]
  let rooms: [Room]
}
struct ChatLine: Decodable, Identifiable {
  let id: UUID
  let author, body: String
  let time: Date
  let mine: Bool
}

@MainActor @Observable final class CommunityStore {
  struct Reply: Decodable {
    let result: String?
    let room: UUID?
    let error: String?
  }
  func observeInbox() async {
    guard let client else { return }
    let channel = client.channel("pact-inbox")
    let events = channel.postgresChange(InsertAction.self, schema: "public", table: "messages")
    do {
      try await channel.subscribeWithError()
      await refresh()
      for await _ in events {
        if Task.isCancelled { break }
        await refresh()
      }
    } catch { if !Task.isCancelled { self.error = "Live updates interrupted. Pull to refresh." } }
    await client.removeChannel(channel)
  }
  var client: SupabaseClient?
  var inbox: Inbox?
  var error: String?
  var busy = false
  func refresh() async {
    guard let client else { return }
    do { inbox = try await client.rpc("pact_inbox").execute().value } catch {
      if !Task.isCancelled { self.error = "Couldn’t load your community. Pull to refresh." }
    }
  }
  @discardableResult func act(
    _ action: String, _ target: String = "", _ value: String = "", token: UUID? = nil
  ) async -> Reply? {
    struct Input: Encodable {
      let action, target, value: String
      let token: UUID?
    }
    guard let client, !busy else { return nil }
    busy = true
    defer { busy = false }
    do {
      let response: Reply = try await client.rpc(
        "pact_social", params: Input(action: action, target: target, value: value, token: token)
      ).execute().value
      if let message = response.error {
        error = message
        return nil
      }
      if !["lookup", "read", "send"].contains(action) { await refresh() }
      return response
    } catch {
      self.error =
        "This action couldn’t be completed. Check your connection and access, then retry."
      return nil
    }
  }
}

struct CommunityScreen: View {
  var sanctuary: SanctuaryID
  @Environment(Journey.self) var journey
  @Environment(\.scenePhase) var phase
  @State private var store = CommunityStore()
  @State private var chats = false
  @State private var search = ""
  @State private var invite = ""
  @State private var group = ""
  @State private var found: String?
  @State private var room: Room?
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 22) {
        Text("Community").font(.largeTitle).fontDesign(.serif)
        Picker("Community", selection: $chats) {
          Text("Discover").tag(false)
          Text("Chats").tag(true)
        }.pickerStyle(.segmented)
        if journey.preview {
          Text("Sign in to connect privately.").font(.footnote).foregroundStyle(Ink.muted)
        }
        if chats { conversations } else { discover }
        if let error = store.error {
          Text(error).font(.footnote)
          Button("Retry refresh") {
            Task {
              store.error = nil
              await store.refresh()
            }
          }
        }
      }.padding(24)
    }.background(sanctuary.theme.background).refreshable { await store.refresh() }
      .task(id: phase) {
        if phase == .active {
          store.client = journey.confirmed ? journey.client : nil
          await store.refresh()
          await store.observeInbox()
        }
      }
      .fullScreenCover(item: $room, onDismiss: { Task { await store.refresh() } }) {
        ThreadScreen(room: $0, store: store)
      }
  }

  @ViewBuilder private var discover: some View {
    HStack {
      VStack(alignment: .leading, spacing: 6) {
        SectionCaption(text: "Your Pact ID")
        Text(store.inbox?.identity ?? "—").font(.title2.monospaced()).textSelection(.enabled)
      }
      Spacer()
      if let id = store.inbox?.identity {
        ShareLink(item: id) { Image(systemName: "square.and.arrow.up") }
      }
    }
    Divider()
    Text("Find a friend").font(.title2)
    HStack {
      TextField("Exact Pact ID", text: $search).autocorrectionDisabled()
        .textInputAutocapitalization(.characters)
      Button("Find") { Task { found = await store.act("lookup", search)?.result } }.disabled(
        search.isEmpty || store.client == nil)
    }
    .onChange(of: search) { _, _ in found = nil }
    if let found {
      HStack {
        Text(found).font(.body.monospaced())
        Spacer()
        Button("Request") {
          Task { if await store.act("request", found) != nil { self.found = nil } }
        }
      }
    }
    contacts("Friend requests", "incoming")
    Divider()
    Text("Private groups").font(.title2)
    HStack {
      TextField("Invite code", text: $invite).textInputAutocapitalization(.never)
        .autocorrectionDisabled()
      Button("Join") {
        Task {
          if let id = await store.act("join", invite)?.room {
            invite = ""
            open(id)
          }
        }
      }.disabled(invite.isEmpty || store.client == nil)
    }
    HStack {
      TextField("New group name", text: $group)
      Button("Create") {
        Task {
          if let id = await store.act("create", "", group)?.room {
            group = ""
            open(id)
          }
        }
      }.disabled(group.isEmpty || store.client == nil)
    }
    Divider()
    Label("Public groups and global chat are closed.", systemImage: "lock").font(.footnote)
      .foregroundStyle(Ink.muted)
  }
  func open(_ id: UUID) {
    chats = true
    room = store.inbox?.rooms.first { $0.id == id }
  }
  @ViewBuilder func contacts(_ heading: String, _ state: String) -> some View {
    let people = store.inbox?.people.filter { $0.state == state } ?? []
    if !people.isEmpty {
      SectionCaption(text: heading)
      ForEach(people) { person in
        HStack {
          Text(person.id).font(.body.monospaced())
          Spacer()
          if state == "incoming" {
            Button("Accept") { Task { await store.act("accept", person.id) } }
          } else if state == "friend" {
            Button("Chat") {
              Task { if let id = await store.act("dm", person.id)?.room { open(id) } }
            }
          }
          Menu {
            Button("Report user") {
              Task { await store.act("report_user", person.id, "Reported from contacts") }
            }
            Button("Block", role: .destructive) { Task { await store.act("block", person.id) } }
          } label: {
            Image(systemName: "ellipsis.circle").frame(minWidth: 34, minHeight: 44)
          }
        }
      }
    }
  }
  @ViewBuilder var conversations: some View {
    contacts("Requests", "incoming")
    contacts("Friends", "friend")
    contacts("Sent requests", "sent")
    if store.inbox?.rooms.isEmpty != false {
      Image(systemName: "bubble.left.and.bubble.right").font(.largeTitle).foregroundStyle(Ink.mint)
        .padding(.top, 26)
      Text("Your conversations").font(.title2)
      Text("Add a friend or join a private group in Discover to start a conversation.")
        .foregroundStyle(Ink.muted)
    }
    ForEach(store.inbox?.rooms ?? []) { item in
      Button {
        room = item
      } label: {
        HStack(spacing: 12) {
          Image(systemName: item.group ? "person.2.fill" : "person.fill").frame(
            width: 42, height: 42
          ).background(Ink.surface, in: Circle())
          VStack(alignment: .leading, spacing: 5) {
            Text(item.title).font(.headline)
            Text(item.preview ?? "Open conversation").font(.subheadline).foregroundStyle(Ink.muted)
              .lineLimit(1)
          }
          Spacer()
          VStack {
            if let time = item.time { Text(time, style: .time).font(.caption2) }
            if item.unread { Circle().fill(Ink.mint).frame(width: 7, height: 7) }
          }
        }.contentShape(Rectangle())
      }.buttonStyle(.plain)
      Divider()
    }
  }
}
