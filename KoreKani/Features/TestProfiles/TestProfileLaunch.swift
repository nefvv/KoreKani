#if DEBUG
import Foundation
import KoreanCore
import SwiftUI

/// Which test profile the app runs, and how its model is built (see `docs/TEST_PROFILES.md`).
///
/// A profile runs on an in-memory store, a separate wiped `UserDefaults` suite and an in-memory
/// reminder scheduler, so the real data and the real notifications are never touched.
@MainActor enum TestProfileLaunch {
    static let argument = "-profile"
    /// `UserDefaults.standard` key that remembers the choice of the DEBUG menu.
    static let storedKey = "debug.testProfile"
    private static let defaultsSuite = "de.korekani.testprofile"

    /// The profile of this launch: `-profile <id>` wins over the stored choice, which `-uitest-reset`
    /// ignores. Changed by `select(_:)`.
    static var selected: TestProfile? = profile(
        arguments: ProcessInfo.processInfo.arguments,
        stored: UserDefaults.standard.string(forKey: storedKey),
        uiTestActive: UITestLaunch.isActive
    )

    /// The profile named by the launch arguments or the stored choice; `nil` for real data.
    static func profile(arguments: [String], stored: String?, uiTestActive: Bool) -> TestProfile? {
        if let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) {
            return TestProfile(rawValue: arguments[index + 1])
        }
        guard !uiTestActive else { return nil }
        return stored.flatMap(TestProfile.init(rawValue:))
    }

    /// Remembers the choice for the next launch and makes it the current one. `nil` = real data.
    static func select(_ profile: TestProfile?) {
        if let profile {
            UserDefaults.standard.set(profile.rawValue, forKey: storedKey)
        } else {
            UserDefaults.standard.removeObject(forKey: storedKey)
        }
        selected = profile
    }

    /// An empty defaults domain for a profile.
    static func freshDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: defaultsSuite) ?? .standard
        defaults.removePersistentDomain(forName: defaultsSuite)
        return defaults
    }

    /// A model for `profile`, seeded from scratch. Not started: the caller calls `start()`.
    static func makeModel(
        _ profile: TestProfile,
        clock: any Clock = SystemClock(),
        defaults: UserDefaults = freshDefaults(),
        keyboard: any KeyboardDetecting = KeyboardDetector(),
        randomSource: any RandomNumberGenerator = SystemRandomNumberGenerator()
    ) throws -> AppModel {
        let content = try ContentLoader.loadBundled()
        let store = ProgressStore(container: try ProgressStore.makeContainer(inMemory: true), content: content)
        let now = clock.now()
        store.reconcile(at: now)
        let settings = AppSettings(defaults: defaults)
        TestProfileSeeder.seed(profile, store: store, settings: settings, content: content, now: now)
        return AppModel(
            content: content,
            store: store,
            clock: clock,
            settings: settings,
            reminders: InMemoryReminderScheduler(),
            keyboard: keyboard,
            randomSource: randomSource
        )
    }
}

extension EnvironmentValues {
    /// Rebuilds the app model from the current launch choice (DEBUG menu → Testprofile).
    @Entry var restartApp: @MainActor () -> Void = {}
}
#endif
