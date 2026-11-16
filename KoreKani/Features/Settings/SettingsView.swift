import SwiftUI

/// The Einstellungen tab (T6.8). Shown inside `RootView`'s `NavigationStack`; use a `Form`.
///
/// Must (R8, R9.4):
/// - lesson batch size 3/5/8/10 (`AppSettings.lessonBatchSizeOptions`, `settings.lessonBatchSize`),
/// - Korean input "Automatisch"/"Immer Silbenbausteine" (`settings.koreanInput`, `KoreanInputMode`),
/// - "Antwort korrigieren erlauben" (`settings.allowCorrection`),
/// - reminders: the toggle calls `Task { await model.setRemindersEnabled(newValue) }` (asks for
///   permission when switched on, reschedules); the time is a `DatePicker(.hourAndMinute)` bound
///   to `model.reminderTime` (reschedules itself); when `model.showsReminderPermissionHint`,
///   a short hint and a button opening `SystemSettings.notificationSettingsURL` with
///   `@Environment(\.openURL)` (`model.reminderAuthorization` refreshes on every activation),
/// - "Fortschritt zurücksetzen" with two confirmations (the first says "Dein Fortschritt, deine
///   eigenen Synonyme und Notizen werden gelöscht."), then `model.resetProgress()`,
/// - About: `model.appVersion`, `model.contentVersion`,
/// - in DEBUG (`#if DEBUG`) a "Debug" section linking to `DebugMenuView`.
/// Controls whose label initializer takes a key (`Toggle("…")`, `Picker("…")`, `Section("…")`)
/// read `Localizable` only: use their label-closure forms with `Text("…", tableName: "Settings")`.
struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Text(verbatim: "SettingsView")
        }
        .navigationTitle("tab.settings")
    }
}

#if DEBUG
#Preview {
    NavigationStack { SettingsView() }.environment(AppModel.firstLaunch)
}
#endif
