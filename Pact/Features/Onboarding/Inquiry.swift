import SwiftUI

struct InquiryChoice: Identifiable, Hashable {
    let id: String
    let title: String
}

/// Short coded answers. Nothing here is a written account of the habit.
enum Inquiry {
    static let arrival = [
        InquiryChoice(id: "quit", title: "I want to stop"),
        InquiryChoice(id: "cut", title: "I want to cut back"),
        InquiryChoice(id: "understand", title: "I want to understand the pattern"),
        InquiryChoice(id: "suggested", title: "Someone I trust suggested it")
    ]
    static let ages = [
        InquiryChoice(id: "under13", title: "Under 13"),
        InquiryChoice(id: "13_15", title: "13–15"),
        InquiryChoice(id: "16_17", title: "16–17"),
        InquiryChoice(id: "18_24", title: "18–24"),
        InquiryChoice(id: "25_34", title: "25–34"),
        InquiryChoice(id: "35_plus", title: "35 or older"),
        InquiryChoice(id: "unspecified", title: "Prefer not to say")
    ]
    static let struggle = [
        InquiryChoice(id: "days", title: "A few days"),
        InquiryChoice(id: "weeks", title: "A few weeks"),
        InquiryChoice(id: "months", title: "Months"),
        InquiryChoice(id: "years", title: "Years")
    ]
    static let last = [
        InquiryChoice(id: "today", title: "Today"),
        InquiryChoice(id: "week", title: "This week"),
        InquiryChoice(id: "month", title: "This month"),
        InquiryChoice(id: "longer", title: "Longer ago")
    ]
    static let times = [
        InquiryChoice(id: "morning", title: "Morning"),
        InquiryChoice(id: "afternoon", title: "Afternoon"),
        InquiryChoice(id: "evening", title: "Evening"),
        InquiryChoice(id: "night", title: "Late at night"),
        InquiryChoice(id: "alone", title: "When I’m alone"),
        InquiryChoice(id: "changes", title: "It changes")
    ]
    static let triggers = [
        InquiryChoice(id: "bored", title: "Boredom"),
        InquiryChoice(id: "stress", title: "Stress"),
        InquiryChoice(id: "alone", title: "Being alone"),
        InquiryChoice(id: "phone", title: "My phone"),
        InquiryChoice(id: "place", title: "A place or a routine"),
        InquiryChoice(id: "feeling", title: "A feeling I don’t want to sit with"),
        InquiryChoice(id: "unsure", title: "I’m not sure")
    ]
    static let aims = [
        InquiryChoice(id: "stop", title: "Stop completely"),
        InquiryChoice(id: "fewer", title: "Have fewer slips"),
        InquiryChoice(id: "steadier", title: "Feel steadier, day to day"),
        InquiryChoice(id: "clearer", title: "See myself more clearly")
    ]

    enum Page: Equatable {
        case arrival, age, blocked, consent, struggle, last, urges, triggers, aim, reminders

        var counted: Bool {
            switch self {
            case .blocked, .consent: false
            default: true
            }
        }
    }

    static func pages(for draft: JourneyDraft) -> [Page] {
        var list: [Page] = [.age]
        if draft.ageBand == "under13" { return list + [.blocked] }
        if draft.younger { list.append(.consent) }
        list.append(contentsOf: [.arrival, .struggle, .last, .urges, .triggers, .aim, .reminders])
        return list
    }

    static func prompt(_ page: Page, younger: Bool) -> (kicker: String, title: String, detail: String) {
        switch page {
        case .arrival:
            ("Before you sign", "What brings you to Pact?", "One honest answer. It shapes where you start.")
        case .age:
            ("A private detail", "How old are you?", "An age range is enough.")
        case .blocked:
            ("", "Pact is for ages 13 and up.", "If you’re younger than that, this isn’t the right place yet. Nothing from this step is saved to an account.")
        case .consent:
            ("Before we go on", "A parent or guardian should know.", "Pact stores only the short answers you choose. Because you’re under 18, talk with a parent or guardian before continuing. This acknowledgment records your answer.")
        case .struggle:
            ("You can skip this", younger ? "How long has this been hard?" : "How long have you struggled with this habit?", "A range is enough. You don’t need to explain it.")
        case .last:
            ("You can skip this", younger ? "When did this last get the better of you?" : "When did you last give in to this habit?", "This only sets how gently Pact starts with you.")
        case .urges:
            ("Select all that apply", "When is it usually hardest?", "Pact uses this for Panic and the kind of tasks you see.")
        case .triggers:
            ("Choose any that fit", "What usually triggers your urges?", "These stay as short labels on your account.")
        case .reminders:
            ("Optional", "When would a reminder help?", "Choose up to three daily times when a reminder would help.")
        case .aim:
            ("Last one", "What do you want to achieve?", "This sets your starting goal. You can change it later.")
        }
    }
}

struct InquiryFlow: View {
    @Binding var draft: JourneyDraft
    var calm: Bool = false
    var backToWelcome: () -> Void
    var logIn: () -> Void
    var finished: () -> Void
    @State private var terms = false
    @State private var reminderPicker = false
    @State private var reminderTime = Date.now
    @State private var editingReminder: Int?
    @State private var replacingSuggestions = false

    private var pages: [Inquiry.Page] { Inquiry.pages(for: draft) }
    private var page: Inquiry.Page {
        let list = pages
        return list[min(max(0, draft.inquiry), list.count - 1)]
    }
    private var number: String {
        let counted = pages.filter(\.counted)
        let index = pages.prefix(draft.inquiry + 1).filter(\.counted).count
        return "\(index) of \(counted.count)"
    }

    var body: some View {
        let copy = Inquiry.prompt(page, younger: draft.younger)
        VStack(spacing: 0) {
            OnboardingBar(back: goBack, trailing: logIn).padding(.horizontal, 24)
            ScrollViewReader { reader in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Color.clear.frame(height: 0).id("questionTop").padding(.bottom, -22)
                    if page != .blocked && page != .consent {
                        ProgressView(value: Double(draft.inquiry + 1), total: Double(pages.count))
                            .tint(OnboardingScene.gold)
                            .accessibilityLabel("Onboarding progress")
                            .accessibilityValue(number)
                        Text(number)
                            .font(.caption.weight(.semibold))
                            .tracking(1.4)
                            .foregroundStyle(Platinum.accent)
                    }
                    if page.counted {
                        BecomingLoopi(stage: 10 + pages.prefix(max(0, draft.inquiry)).filter(\.counted).count, calm: calm)
                            .frame(height: 172)
                            .frame(maxWidth: .infinity)
                            .background(Color(rgb: 0x85817B), in: RoundedRectangle(cornerRadius: 22))
                    }
                    if !copy.kicker.isEmpty {
                        Text(copy.kicker)
                            .font(.subheadline)
                            .foregroundStyle(Platinum.secondary)
                    }
                    Text(copy.title)
                        .font(.system(size: 36, weight: .regular, design: .serif))
                        .tracking(-0.8)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(copy.detail)
                        .font(.body)
                        .foregroundStyle(Platinum.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    choices
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .onChange(of: draft.inquiry) { _, _ in reader.scrollTo("questionTop", anchor: .top) }
            }
            footer
        }
        .background(OnboardingScene())
        .foregroundStyle(Platinum.text)
        .sheet(isPresented: $terms) {
            NavigationStack { TermsScreen() }
                .presentationBackground(PactPalette.background)
        }
    }

    @ViewBuilder private var choices: some View {
        switch page {
        case .arrival:
            single(Inquiry.arrival, selected: draft.arrival) { draft.arrival = $0 }
        case .age:
            single(Inquiry.ages, selected: draft.ageBand) { draft.ageBand = $0 }
        case .blocked:
            EmptyView()
        case .consent:
            VStack(alignment: .leading, spacing: 16) {
                Button {
                    draft.guardianAck.toggle()
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: draft.guardianAck ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(draft.guardianAck ? Platinum.highlight : Platinum.secondary)
                        Text("I’ve talked with a parent or guardian and they agree I can use Pact.")
                            .font(.body)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
                Button("Read how Pact handles this") { terms = true }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Platinum.accent)
                    .frame(minHeight: 44)
            }
        case .struggle:
            single(Inquiry.struggle, selected: draft.struggle) { draft.struggle = $0 }
        case .last:
            single(Inquiry.last, selected: draft.lastEpisode) { draft.lastEpisode = $0 }
        case .urges:
            multi(Inquiry.times, selected: draft.urgeTimes) { toggle(&draft.urgeTimes, $0) }
        case .reminders:
            supportReminders
        case .triggers:
            multi(Inquiry.triggers, selected: draft.triggers) { toggle(&draft.triggers, $0) }
        case .aim:
            single(Inquiry.aims, selected: draft.aim) { draft.aim = $0 }
        }
    }

    private var supportReminders: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChoiceRow(title: "Choose my times", selected: !draft.usesSuggestedSupportTimes && !draft.supportReminderMinutes.isEmpty) {
                if draft.usesSuggestedSupportTimes || draft.supportReminderMinutes.isEmpty {
                    openReminderPicker(replacingSuggestions: draft.usesSuggestedSupportTimes)
                } else if let first = draft.supportReminderMinutes.first {
                    openReminderPicker(editing: first)
                }
            }
            if !draft.usesSuggestedSupportTimes && !draft.supportReminderMinutes.isEmpty {
                ForEach(draft.supportReminderMinutes.sorted(), id: \.self) { minutes in
                    HStack {
                        Button(reminderDate(minutes).formatted(date: .omitted, time: .shortened)) {
                            openReminderPicker(editing: minutes)
                        }
                        Spacer()
                        Button {
                            draft.supportReminderMinutes.removeAll { $0 == minutes }
                        } label: {
                            Image(systemName: "minus.circle")
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Remove " + reminderDate(minutes).formatted(date: .omitted, time: .shortened))
                    }
                    .padding(.leading, 18)
                    .buttonStyle(.plain)
                }
                if draft.supportReminderMinutes.count < 3 {
                    Button("Add another time") { openReminderPicker() }
                        .foregroundStyle(PactPalette.amber)
                        .frame(minHeight: 44)
                }
            }
            ChoiceRow(title: "Suggest times for me", selected: draft.usesSuggestedSupportTimes) {
                let windows = [("morning", 480), ("afternoon", 780), ("evening", 1140), ("night", 1320)]
                let matching = windows.filter { draft.urgeTimes.contains($0.0) }.map(\.1)
                let candidates = matching + [480, 780, 1140]
                var times: [Int] = []
                for minutes in candidates where !times.contains(minutes) && times.count < 3 {
                    times.append(minutes)
                }
                draft.supportReminderMinutes = times.sorted()
                draft.usesSuggestedSupportTimes = true
            }
            if draft.usesSuggestedSupportTimes {
                Text(draft.supportReminderMinutes.map {
                    reminderDate($0).formatted(date: .omitted, time: .shortened)
                }.joined(separator: " · "))
                .font(.footnote)
                .foregroundStyle(Platinum.secondary)
            }
            ChoiceRow(title: "No reminders", selected: draft.supportReminderMinutes.isEmpty) {
                draft.supportReminderMinutes = []
                draft.usesSuggestedSupportTimes = false
            }
        }
        .sheet(isPresented: $reminderPicker) {
            NavigationStack {
                DatePicker("Reminder time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .accessibilityLabel("Reminder time")
                    .navigationTitle("Reminder time")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { reminderPicker = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done", action: saveReminderTime)
                        }
                    }
            }
            .presentationDetents([.height(330)])
        }
    }

    private func reminderDate(_ minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60,
                              second: 0, of: .now) ?? .now
    }

    private func openReminderPicker(editing: Int? = nil, replacingSuggestions: Bool = false) {
        editingReminder = editing
        self.replacingSuggestions = replacingSuggestions
        reminderTime = reminderDate(editing ?? 1140)
        reminderPicker = true
    }

    private func saveReminderTime() {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        var times = replacingSuggestions ? [] : draft.supportReminderMinutes
        if let editingReminder { times.removeAll { $0 == editingReminder } }
        if !times.contains(minutes) { times.append(minutes) }
        draft.supportReminderMinutes = times.sorted()
        draft.usesSuggestedSupportTimes = false
        reminderPicker = false
    }

    private var footer: some View {
        VStack(spacing: 8) {
            if page == .struggle || page == .last {
                Button("Skip this one") {
                    if page == .struggle { draft.struggle = "" }
                    if page == .last { draft.lastEpisode = "" }
                    advance()
                }
                .font(.subheadline)
                .foregroundStyle(Platinum.secondary)
                .frame(minHeight: 44)
            }
            if page != .blocked {
                Button(action: advance) {
                    Text(page == .aim ? "Continue" : "Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(PactPalette.background)
                .background(OnboardingScene.gold, in: Capsule())
                .opacity(canContinue ? 1 : 0.35)
                .disabled(!canContinue)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    private var canContinue: Bool {
        switch page {
        case .arrival: !draft.arrival.isEmpty
        case .age: !draft.ageBand.isEmpty
        case .blocked: false
        case .consent: draft.guardianAck
        case .struggle, .last, .reminders: true
        case .urges: !draft.urgeTimes.isEmpty
        case .triggers: !draft.triggers.isEmpty
        case .aim: !draft.aim.isEmpty
        }
    }

    private func advance() {
        if page == .age && draft.ageBand != "under13" && !draft.younger { draft.guardianAck = false }
        let next = draft.inquiry + 1
        if next < Inquiry.pages(for: draft).count {
            withAnimation(.easeInOut(duration: 0.28)) { draft.inquiry = next }
        } else {
            draft.goal = draft.practiceGoal
            draft.target = draft.practiceTarget
            draft.start = .now
            finished()
        }
    }

    private func goBack() {
        if draft.inquiry == 0 { backToWelcome(); return }
        withAnimation(.easeInOut(duration: 0.28)) { draft.inquiry -= 1 }
    }

    private func single(_ options: [InquiryChoice], selected: String, choose: @escaping (String) -> Void) -> some View {
        VStack(spacing: 10) {
            ForEach(options) { option in
                ChoiceRow(title: option.title, selected: selected == option.id) { choose(option.id) }
            }
        }
    }

    private func multi(_ options: [InquiryChoice], selected: [String], choose: @escaping (String) -> Void) -> some View {
        VStack(spacing: 10) {
            ForEach(options) { option in
                ChoiceRow(title: option.title, selected: selected.contains(option.id)) { choose(option.id) }
            }
        }
    }

    private func toggle(_ values: inout [String], _ id: String) {
        if let index = values.firstIndex(of: id) { values.remove(at: index) }
        else { values.append(id) }
    }
}

struct ChoiceRow: View {
    let title: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Platinum.highlight)
                }
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(selected ? PactPalette.amber.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(selected ? Platinum.accent : Platinum.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
