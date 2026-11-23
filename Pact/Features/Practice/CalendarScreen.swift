import SwiftUI

struct DayChoice: Identifiable { let id: String }

struct CalendarScreen: View {
    @Environment(PracticeStore.self) var store
    @State private var selected: String?
    @State private var editing: DayChoice?
    @State private var deleting = false
    @State private var deleteFailed = false
    private let cal = PracticeDay.calendar
    private var first: Date {
        let components = cal.dateComponents([.year,.month],from:PracticeDay.date(store.month ?? store.today))
        return cal.date(from:components)!
    }
    private var monthPrefix: String { String(PracticeDay.key(first).prefix(7)) }
    private var day: String {
        if let selected, selected.hasPrefix(monthPrefix), selected <= store.today { return selected }
        return store.today.hasPrefix(monthPrefix) ? store.today : PracticeDay.key(first)
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                header
                PactPanel { grid }
                details
                PracticeStatus()
            }.padding(.horizontal,20).padding(.top,12).padding(.bottom,28)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge:.top,spacing:0) {
            Color.clear.frame(height:0).background(Ink.night.ignoresSafeArea(edges:.top))
        }
        .sheet(item:$editing) { DayEditor(day:$0.id) }
        .confirmationDialog("Delete this entry?",isPresented:$deleting,titleVisibility:.visible) {
            Button("Delete entry",role:.destructive) {
                let target = day
                Task { deleteFailed = !(await store.deleteEntry(day:target)) }
            }
        } message: { Text(deleteMessage) }
        .sensoryFeedback(.selection,trigger:day)
    }

    private var deleteMessage: String {
        store.preview ? "This removes the note from this iPhone." : "This clears the note and goal reflection for this day. Check-ins and earned coins stay."
    }

    private var header: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                SectionCaption(text:"Calendar")
                Spacer()
                Button { editing = DayChoice(id:day) } label: {
                    Image(systemName:"plus").font(.system(size:16,weight:.bold)).foregroundStyle(Ink.night)
                        .frame(width:36,height:36).background(Ink.mint,in:Circle())
                        .frame(width:44,height:44).contentShape(Circle())
                }.buttonStyle(.plain)
                .accessibilityLabel(store.entry(on:day) == nil ? "Add entry for \(PracticeDay.long(day))" : "Edit entry for \(PracticeDay.long(day))")
            }
            HStack(spacing:6) {
                Text(PracticeDay.monthName(first)).font(.largeTitle).fontDesign(.serif).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                ForEach([-1,1],id:\.self) { offset in
                    let next = cal.date(byAdding:.month,value:offset,to:first)!
                    Button { shift(to:next) } label: {
                        Image(systemName:offset < 0 ? "chevron.left":"chevron.right").font(.subheadline.weight(.semibold))
                            .frame(width:36,height:36).background(Ink.surface,in:Circle())
                            .frame(width:44,height:44).contentShape(Circle())
                    }.buttonStyle(.plain)
                    .disabled(offset > 0 && PracticeDay.key(next) > store.today)
                    .opacity(offset > 0 && PracticeDay.key(next) > store.today ? 0.35 : 1)
                    .accessibilityLabel(offset < 0 ? "Previous month":"Next month")
                }
            }
        }
    }

    private func shift(to next:Date) {
        store.month = PracticeDay.key(next)
        selected = nil
        Task { await store.refresh() }
    }

    private var grid: some View {
        let offset = (cal.component(.weekday,from:first)+5)%7
        let days = cal.range(of:.day,in:.month,for:first)!.count
        return VStack(spacing:10) {
            HStack(spacing:0) {
                ForEach(Array(["M","T","W","T","F","S","S"].enumerated()),id:\.offset) { _,letter in
                    Text(letter).font(.caption2.weight(.semibold)).foregroundStyle(Ink.muted).frame(maxWidth:.infinity)
                }
            }.accessibilityHidden(true)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:7),spacing:4) {
                ForEach(0..<(offset+days),id:\.self) { index in
                    if index < offset { Color.clear.frame(height:46) } else { dayCell(index-offset+1) }
                }
            }
            VStack(alignment:.leading,spacing:6) {
                HStack(spacing:14) {
                    legend(Circle().fill(Ink.mint).frame(width:5,height:5),"Kept")
                    legend(Capsule().fill(Ink.muted).frame(width:8,height:3),"Relapse")
                    Spacer(minLength:0)
                }
                HStack(spacing:14) {
                    legend(Circle().stroke(Ink.muted,lineWidth:1).frame(width:5,height:5),"No check-in")
                    legend(RoundedRectangle(cornerRadius:3).stroke(Ink.mint.opacity(0.8),lineWidth:1).frame(width:8,height:8),"Today")
                    Spacer(minLength:0)
                }
            }.padding(.top,4).accessibilityHidden(true)
        }
    }

    private func legend(_ mark:some View,_ title:String) -> some View {
        HStack(spacing:5) { mark; Text(title).font(.caption2).foregroundStyle(Ink.muted) }
    }

    private func dayCell(_ d:Int) -> some View {
        let key = PracticeDay.key(cal.date(byAdding:.day,value:d-1,to:first)!)
        let standing = store.standing(on:key)
        let chosen = key == day, current = key == store.today, future = key > store.today
        let hasNote = store.entry(on:key) != nil
        return Button { withAnimation(.snappy(duration:0.22)) { selected = key } } label: {
            VStack(spacing:4) {
                Text(String(d)).font(.callout.weight(chosen || current ? .semibold : .regular)).monospacedDigit()
                    .foregroundStyle(chosen ? Ink.night : future ? Ink.muted.opacity(0.4) : Ink.text)
                HStack(spacing:3) {
                    if !future {
                        switch standing {
                        case .success: Circle().fill(chosen ? Ink.night : Ink.mint).frame(width:5,height:5)
                        case .relapse: Capsule().fill(chosen ? Ink.night : Ink.muted).frame(width:8,height:3)
                        case .open: Circle().stroke(chosen ? Ink.night.opacity(0.45) : Ink.muted.opacity(0.7),lineWidth:1).frame(width:5,height:5)
                        }
                    }
                    if hasNote { Capsule().fill(chosen ? Ink.night.opacity(0.7) : Ink.muted).frame(width:7,height:3) }
                }.frame(height:5)
            }
            .frame(maxWidth:.infinity).frame(height:46)
            .background {
                if chosen { RoundedRectangle(cornerRadius:14).fill(Ink.mint).frame(width:42) }
                else if current { RoundedRectangle(cornerRadius:14).strokeBorder(Ink.mint.opacity(0.55)).frame(width:42) }
            }
            .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(future)
        .accessibilityLabel(PracticeDay.long(key))
        .accessibilityValue([statusLine(key), hasNote ? "Has reflection" : nil].compactMap { $0 }.joined(separator:", "))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private var details: some View {
        let entry = store.entry(on:day)
        let done = store.activities(on:day)
        let tasks = PracticeActivity.daily.filter { done.contains($0.id) }.count
        return PactPanel {
            VStack(alignment:.leading,spacing:16) {
                VStack(alignment:.leading,spacing:4) {
                    HStack {
                        SectionCaption(text:day == store.today ? "Today" : "Selected day")
                        Spacer()
                        Label(store.preview ? "On this iPhone" : "Synced",systemImage:store.preview ? "iphone" : "checkmark.icloud")
                            .font(.caption2.weight(.semibold)).foregroundStyle(store.preview ? Ink.muted : Ink.mint)
                            .padding(.horizontal,9).padding(.vertical,5).background(Ink.raised.opacity(0.6),in:Capsule())
                    }
                    Text(PracticeDay.long(day)).font(.title2).fontDesign(.serif)
                }
                if store.preview {
                    Text("Preview mode. Notes are saved only on this iPhone and aren’t linked to an account. Check-ins and tasks are tracked after you sign in.")
                        .font(.footnote).foregroundStyle(Ink.muted).fixedSize(horizontal:false,vertical:true)
                }
                VStack(alignment:.leading,spacing:6) {
                    Text(statusLine(day)).font(.headline).foregroundStyle(store.standing(on:day) == .success ? Ink.mint : Ink.text)
                    Text(outcomeText(entry?.outcome)).font(.caption).foregroundStyle(Ink.muted)
                }
                VStack(alignment:.leading,spacing:8) {
                    Text("Tasks").font(.subheadline.weight(.semibold))
                    let completed = PracticeActivity.catalog.filter { $0.id != "checkin" && done.contains($0.id) }
                    if store.preview || store.state == nil {
                        Text(store.preview ? "Tasks appear after you sign in." : "—").font(.callout).foregroundStyle(Ink.muted)
                    } else if completed.isEmpty {
                        Text("No tasks completed.").font(.callout).foregroundStyle(Ink.muted)
                    } else {
                        ForEach(completed) { activity in
                            Label(activity.title, systemImage: activity.icon).font(.callout)
                        }
                    }
                    Text("\(tasks)/\(PracticeActivity.daily.count) daily tasks").font(.caption).foregroundStyle(Ink.muted)
                }
                VStack(alignment:.leading,spacing:10) {
                    Text("Reflection").font(.subheadline.weight(.semibold))
                    if let note = entry?.note, !note.isEmpty {
                        Text(note).font(.body).foregroundStyle(Ink.text).fixedSize(horizontal:false,vertical:true)
                            .frame(maxWidth:.infinity,alignment:.leading).padding(14)
                            .background(Ink.night.opacity(0.55),in:RoundedRectangle(cornerRadius:18))
                    } else {
                        Text("Nothing written for this day.").font(.callout).foregroundStyle(Ink.muted)
                    }
                    HStack(spacing:10) {
                        Button { editing = DayChoice(id:day) } label: {
                            Label(entry == nil ? "Add note" : "Edit",systemImage:entry == nil ? "plus" : "pencil")
                                .font(.subheadline.weight(.semibold)).padding(.horizontal,16).frame(minHeight:40)
                                .foregroundStyle(Ink.mint).background(Ink.mint.opacity(0.12),in:Capsule())
                        }.buttonStyle(.plain)
                        if entry != nil {
                            Button { deleting = true } label: {
                                Label("Delete",systemImage:"trash").font(.subheadline.weight(.semibold)).padding(.horizontal,16).frame(minHeight:40)
                                    .foregroundStyle(.red.opacity(0.85)).background(Ink.raised.opacity(0.6),in:Capsule())
                            }.buttonStyle(.plain).disabled(store.busy)
                        }
                    }
                    if deleteFailed { Text("Couldn’t delete this entry. Check your connection and retry.").font(.footnote).foregroundStyle(Ink.muted) }
                }
            }
        }
        .animation(.snappy(duration:0.22),value:day)
        .onChange(of:day) { deleteFailed = false }
    }

    private func statusLine(_ key: String) -> String {
        if store.preview { return "After sign-in" }
        if store.state == nil { return "—" }
        switch store.standing(on: key) {
        case .success: return "Commitment kept"
        case .relapse: return "Relapse recorded"
        case .open:
            if let start = store.state?.start, key < start { return "Before you started" }
            return key == store.today ? "No check-in yet" : "No check-in"
        }
    }

    private func outcomeText(_ outcome:String?) -> String {
        switch outcome {
        case "aligned": "Goal-aligned day"
        case "setback": "Setback recorded"
        default: "Not recorded"
        }
    }
}

struct DayEditor: View {
    let day:String
    @Environment(PracticeStore.self) var store
    @Environment(Journey.self) var journey
    @Environment(\.dismiss) var dismiss
    @State private var note = ""
    @State private var outcome = "unknown"
    @State private var request = UUID()
    @State private var attempted = false
    @State private var deleting = false
    @State private var detent = PresentationDetent.fraction(0.66)
    @FocusState private var writing: Bool
    private struct Draft: Codable { let note,outcome:String }
    private var file: URL? {
        journey.client?.auth.currentUser.map { URL.applicationSupportDirectory.appending(path:"practice-\($0.id)-\(day).json") }
    }
    private var existing: PracticeState.Entry? { store.entry(on:day) }
    private var checkin: Bool { !store.preview && day == store.today && !(store.state?.done.contains("checkin") ?? false) }
    private var canSave: Bool {
        guard !store.busy, note.count <= 4000, store.preview || store.state != nil else { return false }
        return checkin || existing != nil || !note.isEmpty || outcome != "unknown"
    }
    private var scope: String {
        if store.preview { return "Preview · saved only on this iPhone" }
        if checkin { return "Only you can read this. Saving counts as today’s check-in." }
        return day < store.today ? "Only you can read this. Past-day edits don’t earn coins." : "Only you can read this."
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    VStack(alignment:.leading,spacing:4) {
                        SectionCaption(text:checkin ? "Today’s check-in" : existing == nil ? "New entry" : "Edit entry")
                        Text(PracticeDay.long(day)).font(.title2).fontDesign(.serif)
                    }
                    VStack(alignment:.leading,spacing:8) {
                        Text("How did this day fit your goal?").font(.subheadline.weight(.semibold))
                        Picker("Goal reflection",selection:$outcome) {
                            Text("Unspecified").tag("unknown"); Text("Kept").tag("aligned"); Text("Relapse").tag("setback")
                        }.pickerStyle(.segmented)
                    }
                    VStack(alignment:.leading,spacing:8) {
                        Text("Private note").font(.subheadline.weight(.semibold))
                        ZStack(alignment:.topLeading) {
                            TextEditor(text:$note).focused($writing).scrollContentBackground(.hidden).padding(10).frame(minHeight:130)
                            if note.isEmpty {
                                Text("What happened, what helped, what you noticed…").foregroundStyle(Ink.muted)
                                    .padding(.horizontal,15).padding(.vertical,18).allowsHitTesting(false)
                            }
                        }
                        .background(Ink.night.opacity(0.6),in:RoundedRectangle(cornerRadius:18))
                        .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(writing ? Ink.mint.opacity(0.5) : .white.opacity(0.07)))
                        HStack(alignment:.top) {
                            Text(scope).font(.footnote).foregroundStyle(Ink.muted)
                            Spacer()
                            Text("\(note.count)/4000").font(.caption).monospacedDigit().foregroundStyle(note.count > 4000 ? .red : Ink.muted)
                        }
                    }
                    if attempted { Text("Your entry is still here. Retry when connected.").font(.footnote) }
                    if existing != nil {
                        Button(role:.destructive) { deleting = true } label: {
                            Label("Delete entry",systemImage:"trash").font(.subheadline.weight(.semibold))
                        }.disabled(store.busy)
                    }
                }.padding(.horizontal,22).padding(.top,8).padding(.bottom,22)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Ink.surface)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button(checkin ? "Check in" : "Save") { Task { await save() } }.fontWeight(.semibold).disabled(!canSave)
                }
            }
        }
        .presentationDetents([.fraction(0.66),.large],selection:$detent)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground(Ink.surface)
        .onChange(of:writing) { _,focused in if focused { detent = .large } }
        .confirmationDialog("Delete this entry?",isPresented:$deleting,titleVisibility:.visible) {
            Button("Delete entry",role:.destructive) {
                Task {
                    if await store.deleteEntry(day:day) { if let file { try? FileManager.default.removeItem(at:file) }; dismiss() }
                    else { attempted = true }
                }
            }
        } message: {
            Text(store.preview ? "This removes the note from this iPhone." : "This clears the note and goal reflection for this day. Check-ins and earned coins stay.")
        }
        .onAppear {
            note = existing?.note ?? ""; outcome = existing?.outcome ?? "unknown"
            if let file, let data = try? Data(contentsOf:file), let d = try? JSONDecoder().decode(Draft.self,from:data) { note=d.note; outcome=d.outcome }
        }
    }
    private func save() async {
        if await store.saveEntry(day:day,request:request,note:note,outcome:outcome,checkin:checkin) {
            if let file { try? FileManager.default.removeItem(at:file) }
            dismiss()
        } else {
            attempted = true
            if let file { try? JSONEncoder().encode(Draft(note:note,outcome:outcome)).write(to:file,options:[.atomic,.completeFileProtection]) }
        }
    }
}

struct PracticeStatus: View {
    @Environment(PracticeStore.self) var store
    var body: some View {
        if let status = store.status {
            VStack(alignment:.leading) {
                Text(status).font(.footnote).foregroundStyle(Ink.muted)
                if !store.preview { Button("Retry") { Task { await store.refresh() } } }
            }
        } else if store.state == nil { ProgressView("Loading your practice") }
    }
}
