#if DEBUG
import Foundation

/// The UI-test launch argument (T7.2), DEBUG builds only.
///
/// `-uitest-reset` starts the app as freshly installed: an in-memory progress store, settings in
/// a separate `UserDefaults` suite that is wiped on every launch (so onboarding is not done and
/// the time-travel offset is 0), and the standard domain untouched. `AppModel.live()` reads it.
/// Under it, multiple-choice options also carry an accessibility identifier that says whether
/// the option is the right answer, so the walkthrough test can answer correctly.
enum UITestLaunch {
    static let resetArgument = "-uitest-reset"
    private static let defaultsSuite = "de.korekani.uitest"

    static let isActive = ProcessInfo.processInfo.arguments.contains(resetArgument)

    /// An empty defaults domain for this launch.
    static func freshDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: defaultsSuite) ?? .standard
        defaults.removePersistentDomain(forName: defaultsSuite)
        return defaults
    }
}
#endif
