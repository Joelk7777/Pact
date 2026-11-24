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
    static let agesEditable = ages.filter { $0.id != "under13" }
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
        case arrival, age, blocked, consent, struggle, last, urges, triggers, aim

        var counted: Bool {
            switch self {
            case .blocked, .consent: false
            default: true
            }
        }
    }

    static func pages(for draft: JourneyDraft) -> [Page] {
        var list: [Page] = [.arrival, .age]
        if draft.ageBand == "under13" { return list + [.blocked] }
        if draft.younger { list.append(.consent) }
        list.append(contentsOf: [.struggle, .last, .urges, .triggers, .aim])
        return list
    }

    static func prompt(_ page: Page, younger: Bool) -> (kicker: String, title: String, detail: String) {
        switch page {
        case .arrival:
            ("Before you sign", "What brings you to Pact?", "One honest answer. It shapes where you start.")
        case .age:
            ("A private detail", "How old are you?", "We keep an age range, not a birthday. You can skip this.")
        case .blocked:
            ("", "Pact is for ages 13 and up.", "If you’re younger than that, this isn’t the right place yet. Nothing from this step is saved to an account.")
        case .consent:
            ("Before we go on", "A parent or guardian should know.", "Pact stores only the short answers you choose. It does not keep a history of the habit. Because you’re under 18, a parent or guardian needs to know you’re here and agree.")
        case .struggle:
            ("You can skip this", younger ? "How long has this been hard?" : "How long have you struggled with this habit?", "A range is enough. You don’t need to explain it.")
        case .last:
            ("You can skip this", younger ? "When did this last get the better of you?" : "When did you last give in to this habit?", "This only sets how gently Pact starts with you.")
        case .urges:
            ("Choose any that fit", "When are your urges strongest?", "Pact uses this for Panic and the kind of tasks you see.")
        case .triggers:
            ("Choose any that fit", "What usually triggers your urges?", "These stay as short labels on your account.")
        case .aim:
            ("Last one", "What do you want to achieve?", "This sets your starting goal. You can change it later.")
        }
    }
}

struct InquiryFlow: View {
    @Binding var draft: JourneyDraft
    var backToWelcome: () -> Void
    var logIn: () -> Void
    var finished: () -> Void
    @State private var terms = false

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
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if page != .blocked && page != .consent {
                        Text(number)
                            .font(.caption.weight(.semibold))
                            .tracking(1.4)
                            .foregroundStyle(Platinum.accent)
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
            footer
        }
        .background(Color.black.ignoresSafeArea())
        .foregroundStyle(Platinum.text)
        .sheet(isPresented: $terms) {
            NavigationStack { TermsScreen() }
                .presentationBackground(Color.black)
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
                        Text("A parent or guardian knows I’m using Pact and agrees.")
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
        case .triggers:
            multi(Inquiry.triggers, selected: draft.triggers) { toggle(&draft.triggers, $0) }
        case .aim:
            single(Inquiry.aims, selected: draft.aim) { draft.aim = $0 }
        }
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
                .foregroundStyle(.black)
                .background(.white, in: Capsule())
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
        case .struggle, .last: true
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
            .background(selected ? Color.white.opacity(0.06) : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(selected ? Platinum.accent : Platinum.line, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One still frame between the questions and the signature. Uses the existing summit artwork.
struct CommitmentBridge: View {
    var calm: Bool
    var back: () -> Void
    var proceed: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { g in
                Image("Summit")
                    .resizable()
                    .scaledToFill()
                    .frame(width: g.size.width, height: g.size.height * 0.62)
                    .clipped()
                    .overlay(LinearGradient(stops: [
                        .init(color: .clear, location: 0.35),
                        .init(color: .black, location: 1)
                    ], startPoint: .top, endPoint: .bottom))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .opacity(shown || calm ? 1 : 0)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                OnboardingBar(back: back).padding(.horizontal, 24)
                Spacer()
                Text("Your past doesn’t define your future.")
                    .font(.system(size: 40, weight: .regular, design: .serif))
                    .tracking(-0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("You’ve taken the first step toward change. Now it’s time to make a commitment to yourself.")
                    .font(.body)
                    .foregroundStyle(Platinum.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 16)
                Button(action: proceed) {
                    Text("Make my Pact")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.black)
                .background(.white, in: Capsule())
                .padding(.top, 28)
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 12)
            .foregroundStyle(.white)
            .opacity(shown || calm ? 1 : 0)
            .offset(y: shown || calm ? 0 : 12)
        }
        .onAppear {
            guard !calm else { return }
            withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.9)) { shown = true }
        }
    }
}

/// Profile editor for the same coded answers, after onboarding.
struct PracticeFocusScreen: View {
    @Environment(ProfileStore.self) private var profile
    @Environment(\.dismiss) private var dismiss
    @State private var arrival = ""
    @State private var ageBand = ""
    @State private var guardianAck = false
    @State private var struggle = ""
    @State private var lastEpisode = ""
    @State private var urgeTimes: [String] = []
    @State private var triggers: [String] = []
    @State private var aim = ""
    @State private var message: String?
    @State private var saving = false

    private var younger: Bool { ageBand == "13_15" || ageBand == "16_17" }

    var body: some View {
        ProfilePage(title: "Your answers") {
            Text("These stay short on purpose. Pact uses them for your goal, daily tasks, and Panic. It doesn’t keep a written history.")
                .font(.subheadline)
                .foregroundStyle(Ink.muted)
                .fixedSize(horizontal: false, vertical: true)
            group("What brings you here", Inquiry.arrival, single: arrival) { arrival = $0 }
            group("Age range", Inquiry.agesEditable, single: ageBand) { ageBand = $0 }
            if younger {
                Button { guardianAck.toggle() } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: guardianAck ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(guardianAck ? Platinum.highlight : Ink.muted)
                        Text("A parent or guardian knows I’m using Pact and agrees.")
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
            }
            optionalGroup("How long it’s been hard", Inquiry.struggle, single: struggle) { struggle = $0 }
            optionalGroup("When it last happened", Inquiry.last, single: lastEpisode) { lastEpisode = $0 }
            group("When urges are strongest", Inquiry.times, many: urgeTimes) { toggle(&urgeTimes, $0) }
            group("What usually triggers them", Inquiry.triggers, many: triggers) { toggle(&triggers, $0) }
            group("What you want", Inquiry.aims, single: aim) { aim = $0 }
            if let message {
                Text(message).font(.footnote).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Task { await save() }
            } label: {
                Text(saving ? "Saving" : "Save answers")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.black)
            .background(.white, in: Capsule())
            .disabled(saving || aim.isEmpty || arrival.isEmpty || urgeTimes.isEmpty || triggers.isEmpty || (younger && !guardianAck))
            .opacity(aim.isEmpty || arrival.isEmpty ? 0.4 : 1)
        }
        .task {
            if !profile.loaded { await profile.refresh() }
            arrival = profile.arrival
            ageBand = profile.ageBand
            guardianAck = profile.guardianAck
            struggle = profile.struggle
            lastEpisode = profile.lastEpisode
            urgeTimes = profile.urgeTimes
            triggers = profile.triggers
            aim = profile.aim
        }
    }

    private func group(_ title: String, _ options: [InquiryChoice], single: String? = nil, many: [String]? = nil, choose: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            ForEach(options) { option in
                let on = many?.contains(option.id) ?? (single == option.id)
                ChoiceRow(title: option.title, selected: on) { choose(option.id) }
            }
        }
    }

    private func optionalGroup(_ title: String, _ options: [InquiryChoice], single: String, choose: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            ChoiceRow(title: "Prefer not to say", selected: single.isEmpty) { choose("") }
            ForEach(options) { option in
                ChoiceRow(title: option.title, selected: single == option.id) { choose(option.id) }
            }
        }
    }

    private func toggle(_ values: inout [String], _ id: String) {
        if let index = values.firstIndex(of: id) { values.remove(at: index) }
        else { values.append(id) }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let saved = await profile.saveFocus(
            arrival: arrival,
            ageBand: ageBand == "unspecified" ? "" : ageBand,
            guardianAck: younger && guardianAck,
            struggle: struggle,
            lastEpisode: lastEpisode,
            urgeTimes: urgeTimes,
            triggers: triggers,
            aim: aim)
        if saved { dismiss() }
        else { message = profile.error ?? "Couldn’t save these answers." }
    }
}
