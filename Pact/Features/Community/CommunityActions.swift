import SwiftUI
import Supabase

struct PrivateGroupInfo: Decodable {
    let id: UUID
    let title, description, icon: String
    let count: Int
    let people: [String]
}

extension CommunityStore {
    func groupInfo(room: UUID? = nil, invite: String? = nil) async throws -> PrivateGroupInfo {
        guard let client else { throw CancellationError() }
        struct Input: Encodable { let room_id: UUID?; let invite_code: String? }
        return try await client.rpc("private_group_details", params: Input(room_id: room, invite_code: invite)).execute().value
    }
    func createGroup(name: String, description: String, icon: String) async -> UUID? {
        guard !busy, let client else { return nil }
        busy = true
        defer { busy = false }
        do {
            let id: UUID = try await client.rpc("create_private_group", params: ["group_name": name, "group_description": description, "group_icon": icon]).execute().value
            await refresh()
            return id
        } catch { self.error = "Couldn’t create this group. Please try again."; return nil }
    }
}

struct CommunityActionSheet: View {
    let action: CommunityAction
    @Bindable var store: CommunityStore
    var open: (UUID) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var description = ""
    @State private var icon = "person.2.fill"
    @State private var found: String?
    @State private var preview: PrivateGroupInfo?
    @State private var loading = false
    @State private var failure: String?
    @State private var copied = false
    private let icons = ["person.2.fill", "leaf", "mountain.2", "moon", "sun.max", "heart"]
    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var body: some View {
        NavigationStack {
            Form {
                switch action {
                case .friend:
                    if let id = store.inbox?.identity {
                        Section("Your Pact ID") {
                            HStack {
                                Text(id).font(.body.monospaced()).textSelection(.enabled)
                                Spacer()
                                Button(copied ? "Copied" : "Copy") { UIPasteboard.general.string = id; copied = true }
                            }
                        }
                    }
                    Section {
                        TextField("Pact ID", text: $text).textInputAutocapitalization(.characters).autocorrectionDisabled()
                        Button("Find friend") { Task { found = await store.act("lookup", trimmed)?.result } }.disabled(unavailable)
                        if let found {
                            HStack {
                                Text(found)
                                Spacer()
                                Button("Add Friend") {
                                    Task { if await store.act("request", found) != nil { self.found = nil; text = ""; failure = "Friend request sent." } }
                                }.disabled(store.busy)
                            }
                        }
                    }
                    Section("Requests") { ContactRows(store: store, state: "incoming") { id in dismiss(); open(id) } }
                    Section("Sent") { ContactRows(store: store, state: "sent") { _ in } }
                case .join:
                    Section {
                        TextField("Invite code", text: $text).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button(loading ? "Loading…" : "Preview group") { Task { await previewInvite() } }.disabled(unavailable || loading)
                    }
                    if let preview {
                        Section {
                            GroupSummary(info: preview)
                            Button("Join group") {
                                Task {
                                    if let id = await store.act("join", trimmed)?.room { dismiss(); open(id) }
                                }
                            }.disabled(store.busy)
                        }
                    }
                case .create:
                    Section {
                        TextField("Group name", text: $text).onChange(of: text) { _, value in text = String(value.prefix(60)) }
                        TextField("Short description", text: $description, axis: .vertical).lineLimit(2...4)
                            .onChange(of: description) { _, value in description = String(value.prefix(180)) }
                    }
                    Section("Group icon") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
                            ForEach(icons, id: \.self) { item in
                                Button { icon = item } label: {
                                    Image(systemName: item).font(.title2).frame(maxWidth: .infinity, minHeight: 52)
                                        .background(icon == item ? Ink.raised : .clear, in: RoundedRectangle(cornerRadius: 12))
                                }.buttonStyle(.plain).accessibilityLabel(["person.2.fill": "Group", "leaf": "Leaf", "mountain.2": "Mountains", "moon": "Moon", "sun.max": "Sun", "heart": "Heart"][item] ?? item).accessibilityAddTraits(icon == item ? .isSelected : [])
                            }
                        }
                    }
                    Section("Visibility") {
                        Label("Private · Invite only", systemImage: "lock")
                        Label("Public · Coming later", systemImage: "globe").foregroundStyle(Ink.muted)
                    }
                    Button(store.busy ? "Creating…" : "Create Group") {
                        Task { if let id = await store.createGroup(name: trimmed, description: description, icon: icon) { dismiss(); open(id) } }
                    }.disabled(unavailable)
                case .message:
                    TextField("Search friends", text: $text).autocorrectionDisabled()
                    let friends = store.inbox?.people.filter { $0.state == "friend" } ?? []
                    if friends.isEmpty { Text("No friends yet.").foregroundStyle(Ink.muted) }
                    ContactRows(store: store, state: "friend", search: text) { id in dismiss(); open(id) }
                }
                if let failure { Text(failure).font(.footnote).foregroundStyle(Ink.muted) }
                if let error = store.error { Text(error).font(.footnote).foregroundStyle(Ink.muted) }
            }
            .scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively).background(Ink.night)
            .toolbar(.visible, for: .navigationBar)
            .navigationTitle(action.rawValue).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.disabled(store.busy) } }
            .onChange(of: text) { found = nil; preview = nil; failure = nil }
        }.presentationBackground(Ink.night).interactiveDismissDisabled(store.busy)
    }
    private var unavailable: Bool { trimmed.isEmpty || store.client == nil || store.busy }
    private func previewInvite() async {
        loading = true; failure = nil
        let code = trimmed
        do {
            let info = try await store.groupInfo(invite: code)
            if code == trimmed { preview = info }
        } catch { failure = "Invite unavailable or expired." }
        loading = false
    }
}

struct GroupSummary: View {
    let info: PrivateGroupInfo
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ConversationAvatar(icon: info.icon)
            Text(info.title).font(.title2.weight(.semibold))
            if !info.description.isEmpty { Text(info.description).foregroundStyle(Ink.muted) }
            Text("\(info.count) \(info.count == 1 ? "member" : "members") · Private").font(.subheadline).foregroundStyle(Ink.muted)
        }.padding(.vertical, 12)
    }
}

struct GroupDetailScreen: View {
    let room: Room
    @Bindable var store: CommunityStore
    var open: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var info: PrivateGroupInfo?
    @State private var failure = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let info { GroupSummary(info: info) }
                    else if failure { Text("Couldn’t load this group.").foregroundStyle(Ink.muted) }
                    else { ProgressView() }
                    Button("Open conversation", action: open).buttonStyle(.borderedProminent).foregroundStyle(Ink.night)
                    if let info {
                        DisclosureGroup("Members") {
                            ForEach(info.people, id: \.self) { person in Text(person).font(.body.monospaced()).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8) }
                        }
                    }
                }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
            }.background(Ink.night)
            .toolbar(.visible, for: .navigationBar)
            .navigationTitle("Group info").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .task {
                do { info = try await store.groupInfo(room: room.id) }
                catch { failure = true }
            }
        }.presentationBackground(Ink.night)
    }
}
