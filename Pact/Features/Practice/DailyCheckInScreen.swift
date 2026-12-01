import SwiftUI

/// Success is only presented after the server confirms the transaction.
struct DailyCheckInScreen: View {
    @Environment(PracticeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var kept = true
    @State private var reflection = ""
    @State private var saving = false
    @State private var failed = false
    @State private var revealed = false
    @State private var saved = false
    @State private var request = UUID()
    @State private var day = ""
    @FocusState private var writing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if step == 0 {
                        Text("How did you do today?").font(.largeTitle).fontDesign(.serif)
                        option("I stayed committed", icon: "checkmark", kept: true)
                        option("I had a setback", icon: "arrow.turn.up.right", kept: false)
                    } else if step == 1 {
                        Text("Would you like to reflect?").font(.largeTitle).fontDesign(.serif)
                        TextEditor(text: $reflection)
                            .focused($writing)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 200)
                            .padding(12)
                            .background(Ink.surface, in: RoundedRectangle(cornerRadius: 18))
                            .accessibilityLabel("Optional reflection")
                            .onChange(of: reflection) { _, text in
                                if text.count > 4000 { reflection = String(text.prefix(4000)) }
                            }

                    } else {
                        VStack(spacing: 24) {
                            Image(systemName: kept ? "checkmark.circle" : "sun.horizon")
                                .font(.system(size: 72, weight: .ultraLight))
                                .scaleEffect(reduceMotion || revealed ? 1 : 0.94)
                                .opacity(revealed ? 1 : 0)
                            Text(kept ? "You kept your word." : "Your journey continues.")
                                .font(.largeTitle).fontDesign(.serif).multilineTextAlignment(.center)
                            Text(kept ? "One day, one commitment." : "Take a breath. Begin again tomorrow.")
                                .foregroundStyle(Ink.muted).multilineTextAlignment(.center)
                        }.frame(maxWidth: .infinity).padding(.vertical, 64)
                        Button("Back to Home") { dismiss() }
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                }.padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Ink.night)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if step == 1 {
                    VStack(spacing: 12) {
                        if failed {
                            Text("Your check-in hasn’t been confirmed. Please try again.")
                                .font(.footnote).foregroundStyle(Ink.muted)
                        }
                        saveAction
                    }.padding(24).background(Ink.night)
                }
            }
            .toolbar(.visible, for: .navigationBar)
            .navigationTitle("Daily check-in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if step < 2 { Button(step == 1 ? "Back" : "Cancel") { if step == 1 { step = 0 } else { dismiss() } }.disabled(saving) }
                }
            }
        }
        .presentationBackground(Ink.night)
        .interactiveDismissDisabled(saving)
        .sensoryFeedback(.success, trigger: saved)
        .onAppear { day = store.today }
        .task(id: step) {
            guard step == 2 else { return }
            withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.28)) { revealed = true }
            do { try await Task.sleep(for: .seconds(2.5)) } catch { return }
            dismiss()
        }
    }

    private var saveAction: some View {
        Button { Task { await save() } } label: {
            HStack {
                if saving { ProgressView().tint(Ink.night) }
                Text(saving ? "Saving…" : reflection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                     ? "Continue without reflection" : "Save check-in")
            }
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 56)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Ink.night)
        .background(Ink.mint, in: RoundedRectangle(cornerRadius: 18))
        .disabled(saving)
    }

    private func option(_ title: String, icon: String, kept: Bool) -> some View {
        Button { self.kept = kept; step = 1 } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).frame(width: 24)
                Text(title).font(.headline)
                Spacer()
                Image(systemName: "chevron.right").font(.caption)
            }.padding(20).frame(minHeight: 68)
                .background(Ink.surface, in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain)
    }

    private func save() async {
        guard !saving else { return }
        writing = false
        saving = true
        failed = false
        let ok = await store.checkIn(day: day, kept: kept, reflection: reflection, request: request)
        saving = false
        if let confirmed = ok { kept = confirmed; saved = true; step = 2 }
        else { failed = true }
    }
}
