import Supabase
import SwiftUI

struct Contact: Decodable, Identifiable { let id, state: String }
struct Room: Decodable, Identifiable {
  let id: UUID
  let title: String
  let group, owner, unread: Bool
  let preview: String?
  let time: Date?
  var icon: String? = nil
  var description: String? = nil
  var members: Int? = nil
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
    do { inbox = try await client.rpc("pact_inbox").execute().value; error = nil } catch {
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
      error = nil
      if !["lookup", "read", "send"].contains(action) { await refresh() }
      return response
    } catch {
      self.error =
        "This action couldn’t be completed. Check your connection and access, then retry."
      return nil
    }
  }
}

enum CommunityAction: String, Identifiable {
    case friend = "Add Friend", join = "Join with invite code", create = "Create Group", message = "New message"
    var id: Self { self }
}

struct CommunityScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(\.scenePhase) private var phase
    @State private var store = CommunityStore()
    @State private var chats = false
    @State private var search = ""
    @State private var action: CommunityAction?
    @State private var room: Room?
    @State private var detail: Room?

    private var rooms: [Room] {
        (store.inbox?.rooms ?? []).filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || ($0.preview?.localizedCaseInsensitiveContains(search) ?? false) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("Community").font(.largeTitle).fontDesign(.serif)
                    Spacer()
                    if chats {
                        Button { action = .message } label: {
                            Image(systemName: "square.and.pencil").frame(width: 44, height: 44)
                        }.accessibilityLabel("New message")
                    }
                }
                PactSegments(title: "Community", selection: $chats, first: "Discover", second: "Chats")
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Ink.muted)
                    TextField(chats ? "Search chats" : "Search your groups", text: $search)
                        .autocorrectionDisabled()
                    if !search.isEmpty {
                        Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }.accessibilityLabel("Clear search")
                    }
                }
                .padding(12)
                .background(Ink.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(PactPalette.border.opacity(0.65)))
                if journey.preview { Button("Sign in to connect") { journey.endPreview() }.font(.subheadline) }
                if chats { conversations } else { discover }
                if let error = store.error {
                    Text(error).font(.footnote).foregroundStyle(Ink.muted)
                    Button("Retry") { Task { await store.refresh() } }
                } else if !journey.preview && store.inbox == nil { ProgressView("Loading community") }
            }.padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(PactAtmosphere())
        .refreshable { await store.refresh() }
        .task(id: phase) {
            guard phase == .active else { return }
            store.client = journey.confirmed ? journey.client : nil
            await store.refresh()
            await store.observeInbox()
        }
        .sheet(item: $action) { selected in
            CommunityActionSheet(action: selected, store: store) { id in open(id) }
        }
        .sheet(item: $detail) { item in
            GroupDetailScreen(room: item, store: store) { detail = nil; room = item }
        }
        .fullScreenCover(item: $room, onDismiss: { Task { await store.refresh() } }) {
            ThreadScreen(room: $0, store: store)
        }
    }

    @ViewBuilder private var discover: some View {
        VStack(spacing: 0) {
            actionRow(.friend, icon: "person.badge.plus")
            Divider()
            actionRow(.join, icon: "link")
            Divider()
            actionRow(.create, icon: "plus.circle")
        }
        if !(store.inbox?.people.filter { $0.state == "incoming" }.isEmpty ?? true) {
            Text("Friend requests").font(.headline)
            ContactRows(store: store, state: "incoming", open: open)
        }
        Text("Your groups").font(.title2).fontDesign(.serif)
        let groups = rooms.filter(\.group)
        if groups.isEmpty { Text(search.isEmpty ? "No groups yet." : "No matching groups.").font(.subheadline).foregroundStyle(Ink.muted) }
        ForEach(groups) { item in
            Button { detail = item } label: {
                HStack(spacing: 14) {
                    ConversationAvatar(icon: item.icon ?? "person.2.fill")
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title).font(.headline)
                        if let description = item.description, !description.isEmpty { Text(description).font(.subheadline).foregroundStyle(Ink.muted).lineLimit(2) }
                        Text("\(item.members ?? 1) \((item.members ?? 1) == 1 ? "member" : "members") · Private").font(.caption).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(Ink.muted)
                }.frame(minHeight: 64).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        Label("Public groups · Coming later", systemImage: "lock").font(.subheadline).foregroundStyle(Ink.muted).padding(.top, 8)
    }

    private func actionRow(_ item: CommunityAction, icon: String) -> some View {
        Button { action = item } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).frame(width: 26)
                Text(item.rawValue)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Ink.muted)
            }.frame(minHeight: 56).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    @ViewBuilder private var conversations: some View {
        if rooms.isEmpty { Text(search.isEmpty ? "No conversations yet." : "No matching conversations.").font(.subheadline).foregroundStyle(Ink.muted) }
        LazyVStack(spacing: 0) {
            ForEach(rooms) { item in
                Button { room = item } label: {
                    HStack(spacing: 14) {
                        ConversationAvatar(icon: item.group ? item.icon ?? "person.2.fill" : "person.fill")
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.title).font(.headline).lineLimit(1)
                                Spacer(minLength: 8)
                                if let time = item.time { Text(time, format: .dateTime.hour().minute()).font(.caption).foregroundStyle(Ink.muted) }
                            }
                            HStack {
                                Text(item.preview ?? "No messages yet").font(.subheadline).foregroundStyle(Ink.muted).lineLimit(1)
                                Spacer()
                                if item.unread { Circle().fill(Ink.mint).frame(width: 8, height: 8).accessibilityLabel("Unread") }
                            }
                        }
                    }.frame(minHeight: 78).contentShape(Rectangle())
                }.buttonStyle(.plain)
                Divider().padding(.leading, 62)
            }
        }
    }
    private func open(_ id: UUID) {
        chats = true
        search = ""
        room = store.inbox?.rooms.first { $0.id == id }
    }
}

struct ConversationAvatar: View {
    var icon: String
    var body: some View {
        Image(systemName: icon).font(.title3).foregroundStyle(Ink.mint)
            .frame(width: 48, height: 48).background(Ink.surface, in: Circle()).accessibilityHidden(true)
    }
}

struct ContactRows: View {
    @Bindable var store: CommunityStore
    var state: String
    var search = ""
    var open: (UUID) -> Void
    var body: some View {
        ForEach((store.inbox?.people ?? []).filter { $0.state == state && (search.isEmpty || $0.id.localizedCaseInsensitiveContains(search)) }) { person in
            HStack(spacing: 12) {
                ConversationAvatar(icon: "person.fill")
                Text(person.id).font(.subheadline.monospaced())
                Spacer()
                if state == "incoming" {
                    Button("Accept") { Task { await store.act("accept", person.id) } }.disabled(store.busy)
                } else if state == "friend" {
                    Button("Chat") { Task { if let id = await store.act("dm", person.id)?.room { open(id) } } }.disabled(store.busy)
                }
                Menu {
                    Button("Report user") { Task { await store.act("report_user", person.id, "Reported from contacts") } }
                    Button("Block", role: .destructive) { Task { await store.act("block", person.id) } }
                } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }.accessibilityLabel("Contact options")
            }.frame(minHeight: 60)
        }
    }
}
