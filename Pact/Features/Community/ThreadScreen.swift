import Supabase
import SwiftUI

struct ThreadScreen: View {
  let room: Room
  @Bindable var store: CommunityStore
  @Environment(\.dismiss) var dismiss
  @Environment(\.scenePhase) var phase
  @State private var lines = [ChatLine]()
  @State private var bodyText = ""
  @State private var invite = ""
  @State private var more = false
  @State private var tools = false
  @State private var sendToken = UUID()
  @State private var groupInfo: PrivateGroupInfo?
  @State private var loading = true
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Button {
          dismiss()
        } label: {
          Image(systemName: "chevron.left").frame(width: 44, height: 44)
        }.accessibilityLabel("Close conversation")
        VStack(alignment: .leading) {
          Text(room.title).font(.headline).lineLimit(1)
          Text(room.group ? "Private group" : "Direct message").font(.caption).foregroundStyle(
            Ink.muted)
        }
        Spacer()
        Button {
          tools = true
        } label: {
          Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
        }.accessibilityLabel("Conversation options")
      }.padding(.horizontal)
      Divider()
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(spacing: 14) {
            if more {
              Button("Earlier messages") {
                let anchor = lines.first?.id
                Task {
                  await history(older: true)
                  if let anchor { proxy.scrollTo(anchor, anchor: .top) }
                }
              }
            }
            if lines.isEmpty {
              if loading { ProgressView("Loading messages").padding(.vertical, 24) }
              else { Text("No messages yet.").foregroundStyle(Ink.muted).padding(.vertical, 24) }
            }
            ForEach(lines) { line in
              VStack(alignment: line.mine ? .trailing : .leading, spacing: 4) {
                if room.group && !line.mine {
                  Text(line.author).font(.caption).foregroundStyle(Ink.muted)
                }
                Text(line.body).textSelection(.enabled).padding(.horizontal, 16).padding(.vertical, 12).background(
                  line.mine ? Ink.raised : Ink.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).frame(maxWidth: 300, alignment: line.mine ? .trailing : .leading)
                Text(line.time, style: .time).font(.caption2).foregroundStyle(Ink.muted)
              }.frame(maxWidth: .infinity, alignment: line.mine ? .trailing : .leading).id(line.id)
                .contextMenu {
                  if !line.mine {
                    Button("Report message") {
                      Task {
                        await store.act(
                          "report_message", room.id.uuidString, "Reported from thread",
                          token: line.id)
                      }
                    }
                    Button("Block sender", role: .destructive) {
                      Task { if await store.act("block", line.author) != nil { dismiss() } }
                    }
                  }
                }
            }
          }.padding()
        }.scrollDismissesKeyboard(.interactively)
        .onChange(of: lines.last?.id) { _, id in if let id { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .bottom) } }
        }
      }
      if let error = store.error {
        HStack {
          Text(error).font(.footnote).foregroundStyle(Ink.muted)
          Button("Retry") { Task { await history() } }
        }.padding(.horizontal)
      }
      if store.inbox?.enabled == true {
        HStack {
          TextField("Message", text: $bodyText, axis: .vertical).lineLimit(1...5).padding(12).background(Ink.night, in: RoundedRectangle(cornerRadius: 22)).disabled(
            store.busy)
          Button {
            let draft = bodyText
            Task {
              if await store.act("send", room.id.uuidString, draft, token: sendToken) != nil {
                bodyText = ""
                sendToken = UUID()
                await history()
              }
            }
          } label: {
            Image(systemName: "arrow.up").font(.headline)
              .foregroundStyle(Ink.night).frame(width: 44, height: 44).background(Ink.mint, in: Circle())
          }
          .accessibilityLabel("Send message")
          .disabled(
            bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              || bodyText.count > 1600 || store.busy)
        }.padding().background(Ink.surface)
      } else {
        Label("Messaging is paused pending moderation.", systemImage: "lock").font(.footnote)
          .padding()
      }
    }.background(Ink.night)
    .onChange(of: bodyText) { if !store.busy { sendToken = UUID() } }
    .task(id: phase) { if phase == .active { await subscribe() } }.sheet(
      isPresented: $tools
    ) {
      NavigationStack {
        Form {
          if let groupInfo {
            GroupSummary(info: groupInfo)
            Section("Members") {
              ForEach(groupInfo.people, id: \.self) { person in
                HStack {
                  Text(person).font(.subheadline.monospaced())
                  Spacer()
                  if room.owner && person != store.inbox?.identity {
                    Button("Remove", role: .destructive) {
                      Task {
                        if await store.act("remove", room.id.uuidString, person) != nil {
                          self.groupInfo = try? await store.groupInfo(room: room.id)
                        }
                      }
                    }.disabled(store.busy)
                  }
                }
              }
            }
          }
          if room.owner {
            Button("Create one-day invite") {
              Task { invite = await store.act("invite", room.id.uuidString)?.result ?? "" }
            }
            if !invite.isEmpty {
              ShareLink(item: invite)
              Text(invite).textSelection(.enabled)
            }
            Button("Revoke invite") {
              Task {
                await store.act("revoke", room.id.uuidString)
                invite = ""
              }
            }

          } else if !room.group {
            Button("Block contact", role: .destructive) {
              Task {
                if await store.act("block", room.title) != nil {
                  tools = false
                  dismiss()
                }
              }
            }
          }
          if !room.group {
            Button("Report contact") { Task { await store.act("report_user", room.title, "Reported from conversation") } }
          }
          if let error = store.error { Text(error).font(.footnote).foregroundStyle(Ink.muted) }
        }.scrollContentBackground(.hidden).scrollDismissesKeyboard(.interactively).background(Ink.night)
        .task { if room.group { self.groupInfo = try? await store.groupInfo(room: room.id) } }
        .navigationTitle(room.group ? "Group info" : "Contact info").toolbar { Button("Done") { tools = false } }
      }
    }
  }
  func history(older: Bool = false) async {
    guard let client = store.client else { loading = false; return }
    defer { loading = false }
    do {
      var params = ["room_id": room.id.uuidString]
      if older, let first = lines.first { params["before_id"] = first.id.uuidString }
      let page: [ChatLine] = try await client.rpc("pact_history", params: params).execute().value
      if older {
        lines = page.filter { item in !lines.contains { $0.id == item.id } } + lines
      } else if lines.isEmpty || page.isEmpty {
        lines = page
      } else {
        let ids = Set(page.map(\.id))
        lines = (lines.filter { !ids.contains($0.id) } + page).sorted {
          $0.time == $1.time ? $0.id.uuidString < $1.id.uuidString : $0.time < $1.time
        }
      }
      more = page.count == 40
      store.error = nil
    } catch {
      if !Task.isCancelled {
        store.error = "Couldn’t load messages. Reopen the conversation to retry."
      }
    }
  }
  func subscribe() async {
    guard let client = store.client else { return }
    await history()
    await store.act("read", room.id.uuidString)
    let channel = client.channel("room-" + room.id.uuidString)
    let events = channel.postgresChange(
      InsertAction.self, schema: "public", table: "messages",
      filter: .eq("room", value: room.id.uuidString.lowercased()))
    do {
      try await channel.subscribeWithError()
      await history()
      for await _ in events {
        if Task.isCancelled { break }
        await history()
        await store.act("read", room.id.uuidString)
      }
    } catch {
      if !Task.isCancelled {
        store.error = "Live updates are unavailable. Reopen the conversation to reconnect."
      }
    }
    await client.removeChannel(channel)
  }
}
