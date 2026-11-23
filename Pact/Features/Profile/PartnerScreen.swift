import SwiftUI

struct PartnerScreen: View {
    @Environment(Journey.self) private var journey
    @Environment(PracticeStore.self) private var store
    @State private var friends: [Contact] = []
    @State private var choice = ""
    @State private var loaded = false
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        ProfilePage(title: "Accountability Partner") {
            Text("Choose an accepted friend. Panic can open Community so you can reach them. Pact never sends a message for you.")
                .font(.footnote).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            if journey.preview {
                Text("Sign in to choose a partner from your accepted friends.").foregroundStyle(Ink.muted)
            } else if !loaded {
                ProgressView()
            } else {
                Picker("Accountability partner", selection: $choice) {
                    Text("No one yet").tag("")
                    ForEach(friends) { friend in Text(friend.id).tag(friend.id) }
                    if !choice.isEmpty && !friends.contains(where: { $0.id == choice }) {
                        Text("Not an accepted friend").tag(choice)
                    }
                }
                .pickerStyle(.inline)
                if friends.isEmpty {
                    Text("Accept a friend in Community before choosing a partner.").font(.footnote).foregroundStyle(Ink.muted)
                }
            }
            if let message { Text(message).font(.footnote).foregroundStyle(Ink.muted) }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving" : "Save") { Task { await save() } }
                    .disabled(saving || journey.preview || !loaded)
            }
        }
        .task { await load() }
    }

    private func load() async {
        choice = store.state?.partner ?? ""
        guard let client = journey.client, journey.confirmed else { loaded = true; return }
        do {
            let inbox: Inbox = try await client.rpc("pact_inbox").execute().value
            friends = inbox.people.filter { $0.state == "friend" }
            loaded = true
        } catch {
            message = "Couldn’t load friends."
        }
    }

    private func save() async {
        guard let client = journey.client, journey.confirmed else { return }
        if !choice.isEmpty && !friends.contains(where: { $0.id == choice }) {
            message = "Choose an accepted friend, or clear the partner."
            return
        }
        saving = true
        defer { saving = false }
        struct Partner: Encodable { let pact: String }
        do {
            try await client.rpc("set_partner", params: Partner(pact: choice)).execute()
            await store.refresh()
            choice = store.state?.partner ?? ""
            message = "Saved."
        } catch {
            message = "Couldn’t save. Check your connection and try again."
        }
    }
}
