import SwiftUI

/// First-launch onboarding (T6.9), shown by `RootView` instead of the tabs while
/// `model.settings.onboardingDone` is false.
///
/// Must (R1): at most 3 pages in a `TabView` with `.page` style: what the app does ("Lerne
/// koreanische Wörter – Schritt für Schritt"), how it works (levels → lessons → reviews, SF
/// Symbol illustration in the stage-group colors), batch size 3/5/8/10 (default 5) and the
/// "Erinnerungen aktivieren" toggle. "Überspringen" on every page applies the defaults.
/// "Weiter" / "Los geht's". The batch size writes `model.settings.lessonBatchSize`. The reminder
/// toggle calls `Task { await model.setRemindersEnabled(newValue) }`, which asks for notification
/// permission at that moment, not before (R1.5). "Überspringen" restores the defaults
/// (batch size 5, reminders off via `setRemindersEnabled(false)`) and finishes.
/// Finishing sets `model.settings.onboardingDone = true`; `RootView` then shows Home with
/// "Neue Wörter lernen" (R1.4). Strings: `Onboarding` table.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack {
            Text(verbatim: "OnboardingView")
            Button { model.settings.onboardingDone = true } label: { Text("common.done") }.primaryButtonStyle()
        }
        .padding()
    }
}

#if DEBUG
#Preview {
    OnboardingView().environment(AppModel.preview())
}
#endif
