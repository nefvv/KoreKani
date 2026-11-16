import SwiftUI

/// The Start tab (T6.2). Shown inside `RootView`'s `NavigationStack`; do not add another.
///
/// Must show (R2.1–R2.6), all from `AppModel`:
/// - level badge and "X von Y Wörtern gefestigt" with a progress bar (`currentLevelProgress`),
/// - exactly one primary action from `homeAction` (`.reviews`, `.lessons`, `.waiting` as a
///   status card "Alles erledigt 🎉" + "Nächste Wiederholung um 14:00", `.allLearned`),
/// - the lessons as a secondary button when `showsSecondaryLessons`,
/// - the overload hint when `showsOverloadHint`,
/// - the 24 h forecast (Swift Charts, `forecast.buckets` with `count` and `cumulative` labels)
///   and the stage-group row (`stageGroupCounts`, `StageGroupLabel`).
///
/// Times ("um 14:00") are formatted absolutely (`date.formatted(date: .omitted, time: .shortened)`);
/// never relative formats or `Text(_:style: .relative)`, which read the system clock (R12.2).
///
/// **Presentation:** Home owns no presentation state. It starts sessions with
/// `@Environment(\.startSession)`: `startSession(.reviews)` / `startSession(.lessons)`;
/// `RootView` shows the full-screen cover and the level-up sheets (`App/SessionPresentation.swift`).
struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Text(verbatim: "HomeView")
            .navigationTitle("tab.home")
    }
}

#if DEBUG
#Preview("First launch") {
    NavigationStack { HomeView() }.environment(AppModel.firstLaunch)
}
#endif
