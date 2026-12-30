import SwiftUI

/// The tabs of the app.
enum AppTab: Hashable {
    case home, words, games, settings
}

/// What the level-up sheet shows (design §3 "Sheets").
enum LevelUpKind: Identifiable, Equatable {
    /// "Level n freigeschaltet!" with the number of new words (R3.3).
    case levelUp(level: Int, newWordCount: Int)
    /// "Du hast alle Level freigeschaltet" for the last level (R3.5).
    case allUnlocked(level: Int)

    var id: String {
        switch self {
        case .levelUp(let level, _): "levelUp-\(level)"
        case .allUnlocked(let level): "allUnlocked-\(level)"
        }
    }
}

/// The root: onboarding gate, tabs, full-screen sessions, the level sheets, and the timers that
/// keep the model's snapshot fresh (scene activation, once a minute, background).
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = AppTab.home
    /// The one owner of lesson/review presentation (`SessionPresentation.swift`).
    @State private var session: SessionKind?
    @State private var sheet: LevelUpKind?
    /// Set by the sheet's primary button; the lessons start once the sheet is gone.
    @State private var startLessonsAfterSheet = false

    var body: some View {
        Group {
            if model.settings.onboardingDone {
                tabs
            } else {
                OnboardingView()
            }
        }
        .environment(\.startSession, StartSessionAction { session = $0 })
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                model.refresh()
            }
        }
        .onChange(of: scenePhase, initial: true) {
            switch scenePhase {
            case .active:
                model.refresh()
                Task { await model.refreshReminderAuthorization() }
            case .background: model.appDidEnterBackground()
            default: break
            }
        }
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            Tab("tab.home", systemImage: "house", value: AppTab.home) {
                NavigationStack { HomeView() }
            }
            Tab("tab.words", systemImage: "character.book.closed", value: AppTab.words) {
                NavigationStack { WordListView() }
            }
            Tab("tab.games", systemImage: "gamecontroller", value: AppTab.games) {
                NavigationStack { GamesView() }
            }
            Tab("tab.settings", systemImage: "gearshape", value: AppTab.settings) {
                NavigationStack { SettingsView() }
            }
        }
        // The sheet waits for the cover's dismissal to finish (`onDismiss`): presenting during the
        // dismiss animation can be dropped, and the shown flag is already set by then.
        // Presented content gets the model explicitly: SwiftUI can build a presentation's hosting
        // controller before the inherited environment arrives, and `@Environment(AppModel.self)`
        // then traps ("No Observable object of type AppModel found", findings 3 #2). `appEnvironment`
        // does that and also passes the theme and the Korean font.
        .fullScreenCover(item: $session, onDismiss: presentPendingSheet) { kind in
            Group {
                switch kind {
                case .lessons: LessonFlowView()
                case .reviews: ReviewFlowView()
                case .placement: PlacementFlowView()
                case .practiceRecent: ReviewFlowView(practice: .recentLessons)
                case .practiceHarvested: ReviewFlowView(practice: .harvested)
                case .practiceDifficult: ReviewFlowView(practice: .difficult)
                case .gameJamo: JamoGameView()
                case .gameWordSearch: WordSearchGameView()
                case .gameSort: SortGameView()
                case .gameCloze: ClozeGameView()
                }
            }
            .appEnvironment(model)
        }
        .sheet(item: $sheet, onDismiss: sheetDismissed) { kind in
            LevelUpSheet(kind: kind) { startLessonsAfterSheet = model.lessonReadyCount > 0 && !model.isOnVacation }
                .appEnvironment(model)
        }
        .onChange(of: tab, initial: true) { presentPendingSheet() }
        .onChange(of: model.pendingLevelUp) { presentPendingSheet() }
        .onChange(of: model.pendingCompletion) { presentPendingSheet() }
    }

    /// Home is the visible screen: the Start tab, no session on top (design §3 "Sheets").
    private var homeIsVisible: Bool {
        tab == .home && session == nil
    }

    /// Shows the level-up sheet or the completion message once, and sets its flag right away.
    private func presentPendingSheet() {
        guard homeIsVisible, sheet == nil else { return }
        if let level = model.pendingLevelUp {
            let count = model.content.level(number: level)?.items.count ?? 0
            sheet = .levelUp(level: level, newWordCount: count)
            model.markLevelUpShown(level: level)
        } else if let last = model.pendingCompletion {
            sheet = .allUnlocked(level: last)
            model.markCompletionShown(level: last)
        }
    }

    private func sheetDismissed() {
        if startLessonsAfterSheet {
            startLessonsAfterSheet = false
            session = .lessons
        } else {
            presentPendingSheet()
        }
    }
}

#if DEBUG
#Preview("Home") {
    let model = AppModel.reviewsAndLessons
    model.settings.onboardingDone = true
    return RootView().environment(model)
}

#Preview("Onboarding") {
    RootView().environment(AppModel.preview())
}
#endif
