import AppIntents

/// Hands the Shortcuts action the model that is alive in this process (design §15).
///
/// iOS runs the action inside the app process and launches the app in the background when it
/// is not running; `KoreKaniApp` registers this object with `AppDependencyManager` in its
/// initializer, and `AppLaunch.start()` puts the started model here (again after a DEBUG test
/// profile switch). Before a model exists the answer is false: failing open never locks the
/// learner out of an app.
@MainActor final class LearningLockModelProvider {
    static let shared = LearningLockModelProvider()

    var model: AppModel?

    func isLockActive() -> Bool {
        model?.isLockActive() ?? false
    }
}

/// The Shortcuts action "Lern-Sperre aktiv?" (R21.2): true exactly while the Lern-Sperre wants
/// the learner in KoreKani. A personal automation in the Kurzbefehle app asks it whenever one of
/// the chosen apps opens, and opens KoreKani when the answer is true (R21.5).
struct LearningLockActiveIntent: AppIntent {
    static let title = LocalizedStringResource("learninglock.intent.title", table: "LearningLock")
    static let description = IntentDescription(
        LocalizedStringResource("learninglock.intent.description", table: "LearningLock")
    )
    static let openAppWhenRun = false

    @Dependency var provider: LearningLockModelProvider

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: provider.isLockActive())
    }
}
