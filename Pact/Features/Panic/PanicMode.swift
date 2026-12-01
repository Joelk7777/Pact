import SwiftUI

struct PanicMode: View {
    @Binding var selected: PactTab
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(AppearanceSettings.self) private var appearance
    private var calm: Bool { reduced || appearance.reduceMotion }
    @Environment(PracticeStore.self) private var store
    @Environment(ProfileStore.self) private var profile
    @State private var showingExercises = false
    @State private var editingWhy = false
    @State private var editingPartner = false
    @State private var started: Date? = .now
    @State private var elapsed: TimeInterval = 0
    @State private var redirect: String?
    @State private var session: Exercise?
    private var redirects: [(String, String)] { profile.panicRedirects }
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                HStack {
                    Text("Panic").font(.headline)
                    Spacer()
                    Button("Close") { dismiss() }.frame(minHeight: 44)
                }
                PactSegments(title: "Panic", selection: $showingExercises, first: "Breathe", second: "Exercises")
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)

            if showingExercises {
                exercises.pactEntrance()
            } else {
                breathing.pactEntrance()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PactAtmosphere())
        .tint(Ink.mint)
        .onChange(of: showingExercises) { _, showing in
            if showing { pause() }
        }
        .onChange(of: phase) { _, next in
            if next != .active { pause() }
        }
        .task { if !profile.loaded { await profile.refresh() } }
        .sheet(isPresented: $editingWhy) {
            NavigationStack { MotivationScreen() }
                .presentationBackground(Ink.night)
        }
        .sheet(isPresented: $editingPartner) {
            NavigationStack { PartnerScreen() }
                .presentationBackground(Ink.night)
        }
        .fullScreenCover(item: $session) { exercise in
            ExerciseSession(exercise: exercise, calm: calm)
        }
        .onChange(of: session) { _, next in
            if next != nil { pause() }
        }
    }

    private var breathing: some View {
        ScrollView {
            TimelineView(.periodic(from: .now, by: 0.25)) { clock in
                let remaining = breathRemaining(at: clock.date)
                breath(remaining: remaining, at: clock.date)
                    .onChange(of: remaining) { _, next in
                        if next == 0 {
                            elapsed = 60
                            started = nil
                        }
                    }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 30)
        }
    }

    private var exercises: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ExerciseLibrary(intro: nil) { session = $0 }
                energy
                why
                reach
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
        }
    }

    private func breathRemaining(at date: Date) -> Int {
        let running = started.map { max(0, date.timeIntervalSince($0)) } ?? 0
        return max(0, 60 - Int(elapsed + running))
    }

    private func pause() {
        if let started {
            elapsed += max(0, Date.now.timeIntervalSince(started))
            self.started = nil
        }
    }

    private func breath(remaining: Int, at date: Date) -> some View {
        let running = started.map { max(0, date.timeIntervalSince($0)) } ?? 0
        let t = elapsed + running
        let beat = t.truncatingRemainder(dividingBy: 10)
        let inhale = beat < 4
        return VStack(spacing: 16) {
            Text(remaining == 0 ? "Take your time." : started == nil ? "Paused" : inhale ? "Breathe in" : "Breathe out")
                .font(.largeTitle).fontDesign(.serif)
            Circle().stroke(Ink.mint.opacity(0.65), lineWidth: 2)
                .background(Circle().fill(Ink.mint.opacity(0.08)))
                .scaleEffect(calm || remaining == 0 ? 0.8 : 0.65 + 0.35 * (inhale ? beat / 4 : (10 - beat) / 6))
                .frame(width: 160, height: 160)
                .accessibilityHidden(true)
            Text(remaining == 0 ? "Breathing complete" : "\(remaining) seconds")
                .font(.title3.monospacedDigit()).foregroundStyle(Ink.muted)
            Button(remaining == 0 ? "Start again" : started == nil ? "Resume" : "Pause") {
                if remaining == 0 {
                    elapsed = 0
                    started = .now
                } else if started == nil {
                    started = .now
                } else {
                    pause()
                }
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(PactPalette.background)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity)
    }

    private var why: some View {
        let stored = profile.motivation.trimmingCharacters(in: .whitespacesAndNewlines)
        let practice = store.state?.motivation.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let reason = stored.isEmpty ? practice : stored
        return VStack(alignment: .leading, spacing: 12) {
            SectionCaption(text: "Remember your why")
            if reason.isEmpty {
                Text(profile.loaded || profile.preview ? "You haven’t written your reason yet." : "Loading your reason.")
                    .font(.title3).fontDesign(.serif).fixedSize(horizontal: false, vertical: true)
            } else {
                Text(reason).font(.title2).fontDesign(.serif).fixedSize(horizontal: false, vertical: true)
            }
            Button(reason.isEmpty ? "Add your reason" : "Edit reason") { editingWhy = true }
                .disabled(!profile.loaded && !profile.preview)
        }
    }

    private var energy: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionCaption(text: "Redirect your energy")
            ForEach(redirects, id: \.0) { item in
                Button { redirect = item.0 } label: {
                    HStack {
                        Text(item.0).font(.headline)
                        Spacer()
                        if redirect == item.0 { Image(systemName: "checkmark").foregroundStyle(Ink.mint) }
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if item.0 != redirects.last?.0 { Divider() }
            }
            if let redirect, let line = redirects.first(where: { $0.0 == redirect })?.1 {
                Text(line).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                Text("This stays here. It isn’t saved as a task.").font(.caption).foregroundStyle(Ink.muted)
            }
        }
    }

    private var reach: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionCaption(text: "Reach out")
            if let partner = store.state?.partner, !partner.isEmpty {
                Text("Accountability partner").font(.headline)
                Text(partner).font(.title3.monospaced())
                Text("Pact won’t send a message for you.").font(.callout).foregroundStyle(Ink.muted)
                Button("Open Community") {
                    selected = .community
                    dismiss()
                }.buttonStyle(.borderedProminent)
            } else if store.preview || store.state == nil {
                Text("Sign in, then choose an accepted friend as your accountability partner.").foregroundStyle(Ink.muted)
            } else {
                Text("No accountability partner yet.").font(.title3).fontDesign(.serif)
                Text("Choose someone you’ve already accepted in Community. Pact won’t message them for you.")
                    .foregroundStyle(Ink.muted)
                Button("Choose in Profile") { editingPartner = true }.buttonStyle(.bordered)
            }
        }
    }
}
