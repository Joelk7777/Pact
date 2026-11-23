import SwiftUI

struct GoalEditor: View {
    @Environment(PracticeStore.self) var store
    @Environment(Journey.self) var journey
    @Environment(\.dismiss) var dismiss
    @State private var goal = "abstinence"
    @State private var start = Date.now
    @State private var target = 4
    @State private var saving = false
    @State private var failed = false
    var body: some View {
        NavigationStack {
            Form {
                Picker("Personal goal",selection:$goal) { Text("Quit").tag("abstinence"); Text("Cut back").tag("reduction") }
                if goal == "abstinence" { DatePicker("Start",selection:$start,in: ...PracticeDay.date(store.today),displayedComponents:.date) }
                else { Stepper("Goal-aligned days per week: \(target)",value:$target,in:1...7) }
                Text("Changes apply from today. Past entries and Sanctuary unlocks stay yours.")
                if failed { Text("Couldn’t save your goal. Please retry.") }
            }.navigationTitle("Your goal").toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("Save") { Task { await save() } }.disabled(saving) }
            }
        }.environment(\.timeZone,PracticeDay.calendar.timeZone)
        .onAppear { if let s=store.state { goal=s.goal; start=PracticeDay.date(s.start); target=s.target } }
    }
    private func save() async {
        struct Update: Encodable { let new_goal,new_start:String; let new_target:Int }
        guard let client=journey.client, !store.preview else { return }
        saving=true; defer { saving=false }
        do {
            try await client.rpc("set_practice_goal",params:Update(new_goal:goal,new_start:PracticeDay.key(start),new_target:target)).execute()
            await store.refresh(); dismiss()
        } catch { failed=true }
    }
}
