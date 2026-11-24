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
                            .clipped()
                            dock(theme).fixedSize(horizontal: false, vertical: true).layoutPriority(1)
                        }
                        .background(theme.background)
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
            if selected != .home {
                HStack {
                    Spacer(minLength: 0)
                    PanicChip { panic = true }
                }
                .padding(.horizontal, 16)
            }
            BlockNowBar(blocking: blocking) { showBlocking = true }
                .padding(.horizontal, 16)
            HStack(spacing: 0) {
                ForEach(PactTab.allCases) { tab in
                    Button { selected = tab } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 20, weight: selected == tab ? .semibold : .regular))
                            if !typeSize.isAccessibilitySize {
                                Text(tab.rawValue).font(.caption2).lineLimit(1).minimumScaleFactor(0.8)
                            }
                        }
                        .foregroundStyle(selected == tab ? Platinum.text : Platinum.secondary)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tab.rawValue)
                    .accessibilityAddTraits(selected == tab ? .isSelected : [])
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .background {
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(Platinum.surface.opacity(0.78))
                }
            }
            .overlay(Capsule().strokeBorder(Platinum.highlight.opacity(0.16), lineWidth: 0.5))
            .padding(.horizontal, 16)
        }
        .padding(.top, 12)
        .padding(.bottom, 6)
        .background {
            LinearGradient(
                colors: [theme.background.opacity(0), theme.background],
                startPoint: .top,
                endPoint: .center
            )
            .allowsHitTesting(false)
        }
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
