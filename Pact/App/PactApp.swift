import SwiftUI

@main
struct PactApp: App {
    var body: some Scene {
        WindowGroup { JourneyRoot().preferredColorScheme(.dark) }
    }
}

enum PactTab: String, CaseIterable, Identifiable {
    case home = "Home", calendar = "Calendar", avatar = "Avatar", community = "Community"
    var id: Self { self }
    var icon: String {
        switch self {
        case .home: "house"
        case .calendar: "calendar"
        case .avatar: "person.crop.square"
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
    @State private var visited: Set<PactTab> = [Self.initialTab]
    @State private var panic = Self.launchFlag("-openPanic")
    @State private var showBlocking = Self.launchFlag("-openBlocking")
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let theme = appearance.theme
        ZStack {
            ForEach(PactTab.allCases) { tab in
                if visited.contains(tab) {
                    NavigationStack {
                        VStack(spacing: 0) {
                            Group {
                                if tab == .home { HomeScreen(sanctuary: appearance.sanctuary) }
                                else if tab == .calendar { CalendarScreen(sanctuary: appearance.sanctuary) }
                                else if tab == .avatar { AvatarStudio(sanctuary: appearance.sanctuary, active: selected == .avatar) }
                                else { CommunityScreen(sanctuary: appearance.sanctuary) }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .layoutPriority(-1)
                            dock(theme).fixedSize(horizontal: false, vertical: true).layoutPriority(1)
                        }
                        .background(tab == .home ? Platinum.background : theme.background)
                        .toolbar(.hidden, for: .navigationBar)
                    }
                    .opacity(selected == tab ? 1 : 0)
                    .zIndex(selected == tab ? 1 : 0)
                    .allowsHitTesting(selected == tab)
                    .accessibilityHidden(selected != tab)
                }
            }
        }
        .background(theme.background)
        .foregroundStyle(theme.text).tint(theme.accent)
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
        .onChange(of: selected) { _, tab in visited.insert(tab) }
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
        VStack(spacing: 10) {
            if selected != .avatar {
                HStack(spacing: 10) {
                    BlockNowBar(blocking: blocking) { showBlocking = true }
                    PanicChip { panic = true }
                }
                .padding(.horizontal, 20)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            HStack(spacing: 0) {
                ForEach(PactTab.allCases) { tab in
                    Button { selected = tab } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 18, weight: selected == tab ? .semibold : .regular))
                            if !typeSize.isAccessibilitySize {
                                Text(tab.rawValue)
                                    .font(.caption2.weight(selected == tab ? .semibold : .regular))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                        .foregroundStyle(selected == tab ? Platinum.background : Platinum.secondary)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background {
                            if selected == tab { Capsule().fill(Platinum.highlight) }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tab.rawValue)
                    .accessibilityAddTraits(selected == tab ? .isSelected : [])
                }
            }
            .padding(4)
            .background(Capsule().fill(Platinum.background))
            .overlay(Capsule().strokeBorder(Platinum.line, lineWidth: 1))
            .padding(.horizontal, 20)
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(selected == .home ? Platinum.background : theme.background)
        .zIndex(2)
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
        if args.contains("-tabCommunity") { return .community }
        #endif
        return .home
    }
}
