import SwiftUI

struct DayChoice: Identifiable { let id: String }

struct CalendarScreen: View {
    @Environment(PracticeStore.self) var store
    @State private var selected: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var checkExpanded = true
    @State private var tasksExpanded = false
    @State private var notesExpanded = false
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
        .background(PactAtmosphere())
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
        store.preview ? "This removes the note from this iPhone." : "Delete this note? Your check-in and reflection stay."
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
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) { selected = key }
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
        let entry = store.rawEntry(on: day)
        let done = store.activities(on: day)
        let completed = PracticeActivity.catalog.filter { $0.id != "checkin" && done.contains($0.id) }
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(day == store.today ? "Today" : PracticeDay.long(day))
                    .font(.title2).fontDesign(.serif)
                Spacer()
                Button { editing = DayChoice(id: day) } label: {
                    Image(systemName: "square.and.pencil").frame(width: 44, height: 44)
                }.buttonStyle(.plain).accessibilityLabel("Add note")
            }.padding(.bottom, 12)
            DisclosureGroup(isExpanded: $checkExpanded) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(statusLine(day)).foregroundStyle(store.standing(on: day) == .open ? Ink.muted : Ink.text)
                    if let reflection = entry?.reflection, !reflection.isEmpty {
                        Text(reflection).textSelection(.enabled)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
            } label: { Label("Check-In", systemImage: "checkmark.circle").font(.body.weight(.medium)) }
            .padding(.vertical, 16)
            Divider()
            DisclosureGroup(isExpanded: $tasksExpanded) {
                VStack(alignment: .leading, spacing: 8) {
                    if completed.isEmpty {
                        Text("No completed tasks.").foregroundStyle(Ink.muted)
                    }
                    ForEach(completed) { activity in
                        NavigationLink {
                            CalendarTaskDetail(activity: activity, day: day)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: activity.icon).frame(width: 24)
                                Text(activity.title)
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption)
                            }.frame(minHeight: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
            } label: { Label("Completed Tasks", systemImage: "list.bullet").font(.body.weight(.medium)) }
            .padding(.vertical, 16)
            Divider()
            DisclosureGroup(isExpanded: $notesExpanded) {
                VStack(alignment: .leading, spacing: 12) {
                    if let note = entry?.note, !note.isEmpty {
                        Text(note).textSelection(.enabled)
                        HStack(spacing: 24) {
                            Button("Edit") { editing = DayChoice(id: day) }.frame(minHeight: 44)
                            Button("Delete", role: .destructive) { deleting = true }.frame(minHeight: 44).disabled(store.busy)
                        }
                    } else { Text("No notes for this day.").foregroundStyle(Ink.muted) }
                    if deleteFailed { Text("Couldn’t delete the note. Please retry.").font(.footnote).foregroundStyle(Ink.muted) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
            } label: { Label("Notes", systemImage: "note.text").font(.body.weight(.medium)) }
            .padding(.vertical, 16)
        }
        .onChange(of: day) { deleteFailed = false }
    }

    private func statusLine(_ key: String) -> String {
        switch store.standing(on: key) {
        case .success: "I stayed committed"
        case .relapse: "I had a setback"
        case .open: "No check-in recorded."
        }
    }

}

struct DayEditor: View {
    let day: String
    @Environment(PracticeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var saving = false
    @State private var attempted = false
    @FocusState private var writing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text(PracticeDay.long(day)).font(.title2).fontDesign(.serif)
                        Spacer()
                        Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
                            .accessibilityLabel("Close note").disabled(saving)
                    }
                    TextEditor(text: $note)
                        .focused($writing).scrollContentBackground(.hidden)
                        .frame(minHeight: 220).padding(12)
                        .background(Ink.surface, in: RoundedRectangle(cornerRadius: 18))
                        .accessibilityLabel("Note")
                        .onChange(of: note) { _, text in
                            if text.count > 4000 { note = String(text.prefix(4000)) }
                        }
                    if attempted { Text("Your note is still here. Please try again.").font(.footnote).foregroundStyle(Ink.muted) }
                }.padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Ink.night)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                Button {
                    Task {
                        saving = true
                        if await store.saveNote(day: day, note: note) { dismiss() }
                        else { attempted = true }
                        saving = false
                    }
                } label: {
                    Text(saving ? "Saving…" : "Save").font(.headline)
                        .foregroundStyle(Ink.night).frame(maxWidth: .infinity, minHeight: 56)
                        .background(Ink.mint, in: RoundedRectangle(cornerRadius: 18))
                }.buttonStyle(.plain)
                .disabled(saving || store.busy || (!store.preview && store.state == nil))
                .padding(24).background(Ink.night)
            }
        }
        .presentationDetents([.large]).presentationDragIndicator(.visible)
        .presentationBackground(Ink.night)
        .interactiveDismissDisabled(saving)
        .onAppear { note = store.note(on: day) }
    }
}

private struct CalendarTaskDetail: View {
    let activity: PracticeActivity
    let day: String
    @Environment(Journey.self) private var journey
    var body: some View {
        ProfilePage(title: activity.title) {
            Label("Completed", systemImage: "checkmark.circle").foregroundStyle(Ink.muted)
            if let task = TaskLibrary.task(activity.id) { Text(task.instructions) }
            NavigationLink {
                RecordingLibrary(owner: journey.recordingOwner, day: day, activity: activity.id)
            } label: {
                Label("Private recording", systemImage: "video").frame(minHeight: 44)
            }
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
