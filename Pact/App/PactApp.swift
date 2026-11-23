import SwiftUI

@main
struct PactApp: App {
    var body: some Scene {
        WindowGroup { JourneyRoot().preferredColorScheme(.dark) }
    }
}

enum PactTab: String, CaseIterable, Identifiable {
    case home = "Home", calendar = "Calendar", avatar = "Avatar", tasks = "Tasks", community = "Community"
    var id: Self { self }
    var icon: String {
        switch self {
        case .home: "house"
        case .calendar: "calendar"
        case .avatar: "person.crop.square"
        case .tasks: "checklist"
        case .community: "person.2"
        }
    }
}

struct PactShell: View {
    @Environment(Journey.self) private var journey
    @Environment(AppearanceSettings.self) private var appearance
    @Environment(\.scenePhase) private var scenePhase
    @State private var practice = PracticeStore()
    @State private var profile = ProfileStore()
    @State private var blocking = Blocking()
    @State private var selected = Self.initialTab
    @State private var panic = Self.launchFlag("-openPanic")
    @State private var showBlocking = Self.launchFlag("-openBlocking")
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let theme = appearance.theme
        ZStack {
            ForEach(PactTab.allCases) { tab in
                NavigationStack {
                    VStack(spacing: 0) {
                        Group {
                            if tab == .home { HomeScreen(sanctuary: appearance.sanctuary, selected: $selected) }
                            else if tab == .calendar { CalendarScreen().id(appearance.sanctuary) }
                            else if tab == .tasks { TasksScreen().id(appearance.sanctuary) }
                            else if tab == .avatar { AvatarStudio().id(appearance.sanctuary) }
                            else { CommunityScreen().id(appearance.sanctuary) }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .layoutPriority(-1)
                        .clipped()
                        dock(theme).fixedSize(horizontal: false, vertical: true).layoutPriority(1)
                    }
                    .background(theme.background)
                    .toolbar(.hidden, for: .navigationBar)
                }
                .opacity(selected == tab ? 1 : 0)
                .allowsHitTesting(selected == tab)
                .accessibilityHidden(selected != tab)
            }
        }
        .background(theme.background)
        .foregroundStyle(theme.text).tint(theme.accent)
        .animation(nil, value: appearance.sanctuary)
        .environment(practice)
        .environment(profile)
        .environment(blocking)
        .sheet(isPresented: $showBlocking) { BlockingPanel(blocking: blocking) }
        .fullScreenCover(isPresented: $panic) {
            PanicMode(selected: $selected)
                .environment(journey)
                .environment(practice)
                .environment(profile)
        }
        .task(id: scenePhase) {
            practice.configure(journey)
            profile.configure(journey)
            guard scenePhase == .active else { return }
            blocking.refresh()
            while !Task.isCancelled {
                await practice.refresh()
                await profile.refresh()
                blocking.refresh()
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            }
        }
    }

    private func dock(_ theme: SanctuaryTheme) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                BlockNowBar(blocking: blocking) { showBlocking = true }
                Button { panic = true } label: {
                    Text("Panic").font(.caption.weight(.semibold))
                        .frame(minWidth: 62, minHeight: 52)
                        .background(theme.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.09)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Panic support")
            }
            .padding(.horizontal, 14)
            HStack(spacing: 0) {
                ForEach(PactTab.allCases) { tab in
                    Button { selected = tab } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.icon).font(.system(size: 18, weight: .medium))
                            if !typeSize.isAccessibilitySize { Text(tab.rawValue).font(.caption2).lineLimit(1) }
                        }
                        .foregroundStyle(selected == tab ? theme.accent : theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(selected == tab ? theme.raised : .clear, in: Capsule()).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(tab.rawValue)
                    .accessibilityAddTraits(selected == tab ? .isSelected : [])
                }
            }.padding(5).background(theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.09))).padding(.horizontal, 14)
        }
        .padding(.top, 10).padding(.bottom, 5)
        .background(theme.background)
        .id(theme.id)
    }

    private static func launchFlag(_ name: String) -> Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(name)
        #else
        false
        #endif
    }

    private static var initialTab: PactTab {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-tabCalendar") { return .calendar }
        if args.contains("-tabAvatar") { return .avatar }
        if args.contains("-tabTasks") { return .tasks }
        if args.contains("-tabCommunity") { return .community }
        #endif
        return .home
    }
}
