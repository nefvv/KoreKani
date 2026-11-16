#if DEBUG
import SwiftUI

/// The developer menu (T5.4, R12), pushed from a "Debug" section in `SettingsView` and compiled
/// in DEBUG only. Debug strings are German too and live in the Settings table (`settings.debug.…`).
///
/// Must: time travel +1 h / +8 h / +1 d / +7 d / reset (`model.timeTravel(by:)`, `resetClock()`,
/// `clockOffset`), "Alle fälligen jetzt" (`makeAllDue`), "Nächstes Level freischalten"
/// (`unlockNextLevel`), "Fortschritt zurücksetzen ohne Bestätigung" (`resetProgress`), and a
/// readout of the pending reminders (`await model.reminders.pendingDescriptions()`, reload after
/// each action, T6.11). Show the shifted time `model.now` next to the offset.
struct DebugMenuView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Text(verbatim: "DebugMenuView")
        }
    }
}

#Preview {
    NavigationStack { DebugMenuView() }.environment(AppModel.firstLaunch)
}
#endif
