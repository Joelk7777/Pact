import SwiftUI

struct TasksScreen: View {
    @Environment(PracticeStore.self) var store
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var exercises = false
    @State private var route: TaskRoute?
    @State private var browsing = false
    @State private var session: Exercise?
    private var calm: Bool { reduced || appearance.reduceMotion }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                HStack(alignment:.firstTextBaseline) {
                    Text("Your practice").font(.largeTitle).fontDesign(.serif)
                    Spacer(minLength:8)
                    if !exercises && store.state != nil { CoinBalance() }
                }
                Picker("Practice",selection:$exercises) { Text("Daily tasks").tag(false); Text("Exercises").tag(true) }.pickerStyle(.segmented)
                if exercises { ExerciseLibrary { session = $0 } }
                else { DailyTasksSection(route:$route, browsing:$browsing) }
            }
            .padding(.horizontal,20).padding(.top,16).padding(.bottom,28)
            .frame(maxWidth:640).frame(maxWidth:.infinity)
        }
        .scrollIndicators(.hidden)
        .animation(calm ? nil : .snappy(duration:0.25), value: exercises)
        .refreshable { await store.refresh() }
        .sheet(item:$route) { TaskDetail(task:$0.task, record:$0.record) }
        .navigationDestination(isPresented:$browsing) { TaskLibraryScreen() }
        .fullScreenCover(item:$session) { ExerciseSession(exercise:$0, calm:calm) }
    }
}

struct TaskRoute: Identifiable {
    let task: DailyTask
    var record = false
    var id: String { task.id + (record ? ".record" : "") }
}

private struct DailyTasksSection: View {
    @Environment(PracticeStore.self) var store
    @Binding var route: TaskRoute?
    @Binding var browsing: Bool
    var body: some View {
        let tasks = store.tasks
        VStack(alignment:.leading,spacing:14) {
            VStack(alignment:.leading,spacing:8) {
                ViewThatFits(in:.horizontal) {
                    HStack(alignment:.firstTextBaseline) { heading; Spacer(); progressText }
                    VStack(alignment:.leading,spacing:4) { heading; progressText }
                }
                Text("Three quick ways to redirect an urge. Most take under a minute.")
                    .font(.subheadline).foregroundStyle(Ink.muted)
                ProgressView(value:Double(tasks.doneCount), total:Double(max(tasks.tasks.count,1)))
                    .tint(Ink.mint).accessibilityHidden(true)
            }
            if tasks.plan == nil {
                if let error = tasks.error {
                    PactPanel {
                        VStack(alignment:.leading,spacing:10) {
                            Text(error).font(.callout).foregroundStyle(Ink.muted)
                            Button("Retry") { Task { await store.refresh() } }.tint(Ink.mint)
                        }
                    }
                } else { ProgressView("Loading today’s tasks").frame(maxWidth:.infinity,minHeight:120) }
            }
            ForEach(tasks.tasks) { task in
                DailyTaskCard(task:task, done:tasks.isDone(task.id), coins:tasks.coins(task.id), preview:tasks.preview,
                              open:{ route = TaskRoute(task:task) }, record:{ route = TaskRoute(task:task, record:true) })
            }
            if tasks.preview && tasks.plan != nil {
                Label("Preview · progress stays on this iPhone and earns no coins.", systemImage:"iphone")
                    .font(.footnote).foregroundStyle(Ink.muted)
            }
            Button { browsing = true } label: {
                HStack(spacing:14) {
                    Image(systemName:"square.grid.2x2").foregroundStyle(Ink.mint).frame(width:28)
                    VStack(alignment:.leading,spacing:2) {
                        Text("Browse all tasks").font(.headline).foregroundStyle(Ink.text)
                        Text("\(TaskLibrary.all.count) quick activities in four categories").font(.caption).foregroundStyle(Ink.muted)
                    }
                    Spacer(minLength:8)
                    Image(systemName:"chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Ink.muted)
                }
                .padding(16).frame(minHeight:60)
                .background(Ink.card, in:RoundedRectangle(cornerRadius:20))
                .overlay(RoundedRectangle(cornerRadius:20).strokeBorder(Ink.line.opacity(0.6)))
                .contentShape(RoundedRectangle(cornerRadius:20))
            }.buttonStyle(.plain)
            Text(store.state.map { "New tasks at midnight · " + $0.zone.replacingOccurrences(of:"_",with:" ") } ?? "New tasks at midnight")
                .font(.footnote).foregroundStyle(Ink.muted)
            if store.error != nil && !store.preview { PracticeStatus() }
        }
    }
    private var heading: some View { Text("Today’s tasks").font(.title3.weight(.semibold)).fixedSize() }
    @ViewBuilder private var progressText: some View {
        if store.tasks.plan != nil {
            Text("\(store.tasks.doneCount) of \(store.tasks.tasks.count) done").font(.subheadline.monospacedDigit()).foregroundStyle(Ink.muted).fixedSize()
        }
    }
}

private struct DailyTaskCard: View {
    let task: DailyTask
    let done: Bool
    let coins: Int?
    let preview: Bool
    let open: () -> Void
    let record: () -> Void
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        Button(action:open) {
            HStack(alignment:.top,spacing:14) {
                if !size.isAccessibilitySize { chip }
                VStack(alignment:.leading,spacing:8) {
                    if size.isAccessibilitySize { chip }
                    Text(task.title).font(.headline).foregroundStyle(Ink.text).strikethrough(done, color:Ink.muted)
                        .fixedSize(horizontal:false, vertical:true)
                    Text(task.instructions).font(.subheadline).foregroundStyle(Ink.muted).lineLimit(size.isAccessibilitySize ? 4 : 2)
                    HStack(spacing:8) {
                        Label(task.duration, systemImage:"timer").font(.caption.weight(.medium)).foregroundStyle(Ink.muted)
                            .padding(.horizontal,9).padding(.vertical,5).background(Ink.raised.opacity(0.55), in:Capsule())
                        if done {
                            Label(coins.map { $0 > 0 ? "Done · +\($0)" : "Done" } ?? "Done", systemImage:"checkmark.circle.fill")
                                .font(.caption.weight(.semibold)).foregroundStyle(Ink.mint)
                        }
                    }
                    .padding(.trailing, done ? 0 : 96)
                }
                Spacer(minLength:0)
            }
            .padding(16)
            .frame(maxWidth:.infinity, alignment:.leading)
            .background(Ink.card, in:RoundedRectangle(cornerRadius:22))
            .overlay(RoundedRectangle(cornerRadius:22).strokeBorder(done ? Ink.mint.opacity(0.35) : Ink.line.opacity(0.6)))
            .contentShape(RoundedRectangle(cornerRadius:22))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(task.title), \(task.duration)\(done ? ", completed" : "")")
        .accessibilityHint("Opens instructions")
        .overlay(alignment:.bottomTrailing) {
            if !done {
                Button(action:record) {
                    Label("Record", systemImage:"video.fill").font(.caption.weight(.semibold)).foregroundStyle(Ink.mint)
                        .padding(.horizontal,12).frame(minHeight:34)
                        .background(Ink.mint.opacity(0.12), in:Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(12)
                .accessibilityLabel("Record \(task.title), optional")
            }
        }
    }
    private var chip: some View {
        Image(systemName: done ? "checkmark" : task.icon)
            .font(.system(size:19, weight:.medium)).foregroundStyle(done ? Ink.night : Ink.mint)
            .frame(width:46,height:46)
            .background(done ? Ink.mint : Ink.mint.opacity(0.12), in:Circle())
            .accessibilityHidden(true)
    }
}

struct TaskLibraryScreen: View {
    @Environment(PracticeStore.self) var store
    @State private var route: TaskRoute?
    var body: some View {
        let tasks = store.tasks
        List {
            Section {
                Text("Today’s three come from this library. Only today’s tasks earn coins, but you can try any of them anytime.")
                    .font(.footnote).foregroundStyle(Ink.muted).listRowBackground(Color.clear)
            }
            ForEach(DailyTask.Category.allCases) { category in
                Section {
                    ForEach(TaskLibrary.all.filter { $0.category == category }) { task in
                        Button { route = TaskRoute(task:task) } label: {
                            HStack(spacing:14) {
                                Image(systemName:task.icon).foregroundStyle(Ink.mint).frame(width:28).accessibilityHidden(true)
                                VStack(alignment:.leading,spacing:2) {
                                    Text(task.title).foregroundStyle(tasks.avoided.contains(task.id) ? Ink.muted : Ink.text)
                                    Text(tasks.avoided.contains(task.id) ? "\(task.duration) · not suggested" : task.duration)
                                        .font(.caption).foregroundStyle(Ink.muted)
                                }
                                Spacer(minLength:8)
                                if tasks.isAssigned(task.id) {
                                    Text(tasks.isDone(task.id) ? "Done" : "Today").font(.caption.weight(.semibold)).foregroundStyle(Ink.mint)
                                }
                            }
                            .frame(minHeight:44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Ink.card)
                    }
                } header: {
                    Label(category.title, systemImage:category.icon).foregroundStyle(Ink.muted)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Ink.night.ignoresSafeArea())
        .navigationTitle("All tasks")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for:.navigationBar)
        .toolbarBackground(Ink.night, for:.navigationBar)
        .toolbarBackground(.visible, for:.navigationBar)
        .sheet(item:$route) { TaskDetail(task:$0.task) }
    }
}

struct AvatarStudio: View {
    @Environment(PracticeStore.self) var store
    @State private var section = "Hair"
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack { Text("Studio").font(.largeTitle).fontDesign(.serif); Spacer(); CoinBalance() }
                Color.clear.frame(height:205).accessibilityLabel("Reserved avatar showcase")
                SectionCaption(text:"Customization")
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack { ForEach(["Hair","Outfits","Accessories","Shop"],id:\.self) { name in
                        Button(name) { section = name }.buttonStyle(.bordered).tint(section == name ? Ink.mint : Ink.muted)
                    } }
                }
                Divider()
                Text(section == "Shop" ? "Shop" : "Your inventory").font(.title2)
                Text(section == "Shop" ? "The shop opens in a future update." : "\(section) customization will be available here.").foregroundStyle(Ink.muted)
            }.padding(24)
        }
    }
}

struct CoinBalance: View {
    @Environment(PracticeStore.self) var store
    var body: some View {
        Label(store.state.map { String($0.coins) } ?? "—",systemImage:"circle.circle").font(.subheadline.bold()).foregroundStyle(Ink.mint)
            .accessibilityLabel(store.state.map { "\($0.coins) coins" } ?? "Balance unavailable")
    }
}
