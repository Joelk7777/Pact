import SwiftUI

struct DayChoice: Identifiable { let id: String }

struct CalendarScreen: View {
    var sanctuary: SanctuaryID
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
            VStack(alignment: .leading, spacing: 0) {
                monthHeader
                grid.padding(.top, 18)
                dayPage.padding(.top, 22)
                PracticeStatus().padding(.top, 24)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background(sanctuary.theme.background)
        .safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(Ink.night.ignoresSafeArea(edges: .top))
        }
        .sheet(item: $editing) { DayEditor(day: $0.id) }
        .confirmationDialog("Delete this entry?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete entry", role: .destructive) {
                let target = day
                Task { deleteFailed = !(await store.deleteEntry(day: target)) }
            }
        } message: { Text(deleteMessage) }
        .sensoryFeedback(.selection, trigger: day)
    }

    private var deleteMessage: String {
        store.preview ? "This removes the note from this iPhone." : "This clears the note and goal reflection for this day. Check-ins and earned coins stay."
    }

    private var monthHeader: some View {
        HStack(alignment: .center, spacing: 4) {
            Text(PracticeDay.monthName(first))
                .font(.largeTitle)
                .fontDesign(.serif)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Spacer(minLength: 8)
            monthShift(-1)
            monthShift(1)
        }
    }

    private func monthShift(_ offset: Int) -> some View {
        let next = cal.date(byAdding: .month, value: offset, to: first)!
        let blocked = offset > 0 && PracticeDay.key(next) > store.today
        return Button { shift(to: next) } label: {
            Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(blocked)
        .opacity(blocked ? 0.3 : 1)
        .accessibilityLabel(offset < 0 ? "Previous month" : "Next month")
    }

    private func shift(to next:Date) {
        store.month = PracticeDay.key(next)
        selected = nil
        Task { await store.refresh() }
    }

    private var grid: some View {
        let offset = (cal.component(.weekday, from: first) + 5) % 7
        let days = cal.range(of: .day, in: .month, for: first)!.count
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        return VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Ink.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .frame(height: 18)
                }
            }
            .accessibilityHidden(true)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<(offset + days), id: \.self) { index in
                    if index < offset {
                        Color.clear.frame(height: 44)
                    } else {
                        dayCell(index - offset + 1)
                    }
                }
            }
        }
    }

    private func dayCell(_ d: Int) -> some View {
        let key = PracticeDay.key(cal.date(byAdding: .day, value: d - 1, to: first)!)
        let standing = store.standing(on: key)
        let chosen = key == day, current = key == store.today, future = key > store.today
        let hasNote = store.entry(on: key) != nil
        return Button {
            withAnimation(.snappy(duration: 0.22)) { selected = key }
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if chosen {
                        Circle().fill(Ink.mint)
                    } else if current {
                        Circle().strokeBorder(Ink.mint, lineWidth: 1.5)
                    }
                    Text(String(d))
                        .font(.callout.weight(chosen || current ? .semibold : .regular))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(chosen ? Ink.onAccent : future ? Ink.muted.opacity(0.4) : Ink.text)
                }
                .frame(width: 32, height: 32)
                dayMark(standing: standing, hasNote: hasNote, future: future)
                    .frame(height: 4)
                    .opacity(chosen ? 0 : 1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(future)
        .accessibilityLabel(PracticeDay.long(key))
        .accessibilityValue([statusLine(key), hasNote ? "Has reflection" : nil].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    @ViewBuilder
    private func dayMark(standing: DayStanding, hasNote: Bool, future: Bool) -> some View {
        if future {
            Color.clear
        } else {
            switch standing {
            case .success:
                Circle().fill(Ink.mint).frame(width: 4, height: 4)
            case .relapse:
                Capsule().fill(Ink.muted).frame(width: 8, height: 2)
            case .open where hasNote:
                Circle().strokeBorder(Ink.muted, lineWidth: 1).frame(width: 4, height: 4)
            default:
                Color.clear
            }
        }
    }

    private var dayPage: some View {
        let entry = store.entry(on: day)
        let done = store.activities(on: day)
        let tasks = PracticeActivity.daily.filter { done.contains($0.id) }.count
        let completed = PracticeActivity.catalog.filter { $0.id != "checkin" && done.contains($0.id) }
        let note = entry?.note ?? ""
        return VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(day == store.today ? "Today" : PracticeDay.long(day))
                            .font(.title2)
                            .fontDesign(.serif)
                            .fixedSize(horizontal: false, vertical: true)
                        if day == store.today {
                            Text(PracticeDay.long(day))
                                .font(.subheadline)
                                .foregroundStyle(Ink.muted)
                        }
                    }
                    Spacer(minLength: 8)
                    Button { editing = DayChoice(id: day) } label: {
                        Text(entry == nil ? "Add note" : "Edit")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Ink.mint)
                            .frame(minHeight: 44)
                            .fixedSize()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry == nil ? "Add entry for \(PracticeDay.long(day))" : "Edit entry for \(PracticeDay.long(day))")
                }
                if store.preview {
                    Text("Preview mode. Notes are saved only on this iPhone and aren’t linked to an account. Check-ins and tasks are tracked after you sign in.")
                        .font(.footnote)
                        .foregroundStyle(Ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(statusLine(day))
                        .font(.headline)
                        .foregroundStyle(store.standing(on: day) == .success ? Ink.mint : Ink.text)
                    if entry?.outcome == "aligned" {
                        Text("Goal-aligned day").font(.subheadline).foregroundStyle(Ink.muted)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                if !note.isEmpty {
                    Text("Reflection").font(.headline)
                    Text(note)
                        .font(.body)
                        .lineSpacing(4)
                        .foregroundStyle(Ink.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text("Nothing written for this day.")
                        .font(.body)
                        .foregroundStyle(Ink.muted)
                }
                if entry != nil {
                    Button { deleting = true } label: {
                        Text("Delete")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.red.opacity(0.9))
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.busy)
                }
                if deleteFailed {
                    Text("Couldn’t delete this entry. Check your connection and retry.")
                        .font(.footnote)
                        .foregroundStyle(Ink.muted)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Tasks").font(.headline)
                    Spacer(minLength: 8)
                    if !store.preview, store.state != nil, !PracticeActivity.daily.isEmpty {
                        Text("\(tasks) of \(PracticeActivity.daily.count)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Ink.muted)
                    }
                }
                if store.preview || store.state == nil {
                    Text(store.preview ? "Tasks appear after you sign in." : "—")
                        .font(.body)
                        .foregroundStyle(Ink.muted)
                } else if completed.isEmpty {
                    Text("No tasks completed.")
                        .font(.body)
                        .foregroundStyle(Ink.muted)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(completed) { activity in
                            HStack(spacing: 12) {
                                Image(systemName: activity.icon)
                                    .font(.body)
                                    .foregroundStyle(Ink.mint)
                                    .frame(width: 22)
                                Text(activity.title).font(.body)
                            }
                        }
                    }
                }
            }

        }
        .animation(.snappy(duration: 0.22), value: day)
        .onChange(of: day) { deleteFailed = false }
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
