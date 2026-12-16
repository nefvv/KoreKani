import Foundation
import Observation

/// How Recall answers are given from stage 5 on (design §5, R8.1).
enum KoreanInputMode: String, CaseIterable, Sendable {
    /// Typing when a Korean keyboard is active, otherwise syllable tiles (R10.1).
    case auto
    /// Always syllable tiles ("Immer Silbenbausteine").
    case tiles
}

/// Settings and one-time flags in `UserDefaults` (design §4).
///
/// `@AppStorage` does not compile inside `@Observable` classes, so every value is a computed
/// property over the injected defaults that reports to the observation registrar itself.
/// Keys prefixed `settings.` can later move to `NSUbiquitousKeyValueStore`; `state.` keys are
/// one-time flags of this device. A progress reset (R8.2) changes neither group.
@Observable @MainActor final class AppSettings {
    /// The choices offered for the lesson batch size (R4.2, R8.1).
    static let lessonBatchSizeOptions = [3, 5, 8, 10]

    private enum Key {
        static let lessonBatchSize = "settings.lessonBatchSize"
        static let koreanInput = "settings.koreanInput"
        static let allowCorrection = "settings.allowCorrection"
        static let remindersEnabled = "settings.remindersEnabled"
        static let reminderMinutes = "settings.reminderMinutes"
        static let autoPlayAudio = "settings.autoPlayAudio"
        static let speedMode = "settings.speedMode"
        static let vacationStart = "settings.vacationStart"
        static let onboardingDone = "state.onboardingDone"
        static let keyboardHintShown = "state.keyboardHintShown"
        static let debugClockOffset = "debug.clockOffset"
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Items per lesson (R4.2). Default 5.
    var lessonBatchSize: Int {
        get {
            access(keyPath: \.lessonBatchSize)
            return defaults.object(forKey: Key.lessonBatchSize) as? Int ?? 5
        }
        set {
            withMutation(keyPath: \.lessonBatchSize) { defaults.set(newValue, forKey: Key.lessonBatchSize) }
        }
    }

    /// Default `.auto`.
    var koreanInput: KoreanInputMode {
        get {
            access(keyPath: \.koreanInput)
            return defaults.string(forKey: Key.koreanInput).flatMap(KoreanInputMode.init(rawValue:)) ?? .auto
        }
        set {
            withMutation(keyPath: \.koreanInput) { defaults.set(newValue.rawValue, forKey: Key.koreanInput) }
        }
    }

    /// "Antwort korrigieren erlauben" (R5.11). Default on.
    var allowCorrection: Bool {
        get {
            access(keyPath: \.allowCorrection)
            return defaults.object(forKey: Key.allowCorrection) as? Bool ?? true
        }
        set {
            withMutation(keyPath: \.allowCorrection) { defaults.set(newValue, forKey: Key.allowCorrection) }
        }
    }

    /// Daily reminders (R9.1). Default off.
    var remindersEnabled: Bool {
        get {
            access(keyPath: \.remindersEnabled)
            return defaults.object(forKey: Key.remindersEnabled) as? Bool ?? false
        }
        set {
            withMutation(keyPath: \.remindersEnabled) { defaults.set(newValue, forKey: Key.remindersEnabled) }
        }
    }

    /// Reminder time in minutes after midnight. Default 1080 (18:00).
    var reminderMinutes: Int {
        get {
            access(keyPath: \.reminderMinutes)
            return defaults.object(forKey: Key.reminderMinutes) as? Int ?? 1080
        }
        set {
            withMutation(keyPath: \.reminderMinutes) { defaults.set(newValue, forKey: Key.reminderMinutes) }
        }
    }

    /// "Aussprache automatisch abspielen" (R16.3). Default on (findings 3). Read with `bool(forKey:)`
    /// once set, so a launch argument (`-settings.autoPlayAudio NO`, a string) counts too.
    var autoPlayAudio: Bool {
        get {
            access(keyPath: \.autoPlayAudio)
            return defaults.object(forKey: Key.autoPlayAudio) == nil ? true : defaults.bool(forKey: Key.autoPlayAudio)
        }
        set {
            withMutation(keyPath: \.autoPlayAudio) { defaults.set(newValue, forKey: Key.autoPlayAudio) }
        }
    }

    /// "Schnellmodus" (R18): a correct answer goes to the next question at once. Default off.
    var speedMode: Bool {
        get {
            access(keyPath: \.speedMode)
            return defaults.bool(forKey: Key.speedMode)
        }
        set {
            withMutation(keyPath: \.speedMode) { defaults.set(newValue, forKey: Key.speedMode) }
        }
    }

    /// When vacation mode was turned on (R17, design §12); nil while it is off. Only `AppModel`
    /// writes it (`startVacation()`, `endVacation()`, `resetProgress()`).
    var vacationStart: Date? {
        get {
            access(keyPath: \.vacationStart)
            return defaults.object(forKey: Key.vacationStart) as? Date
        }
        set {
            withMutation(keyPath: \.vacationStart) {
                if let newValue { defaults.set(newValue, forKey: Key.vacationStart) }
                else { defaults.removeObject(forKey: Key.vacationStart) }
            }
        }
    }

    /// Onboarding finished or skipped (R1). Kept by a progress reset.
    var onboardingDone: Bool {
        get {
            access(keyPath: \.onboardingDone)
            return defaults.bool(forKey: Key.onboardingDone)
        }
        set {
            withMutation(keyPath: \.onboardingDone) { defaults.set(newValue, forKey: Key.onboardingDone) }
        }
    }

    /// The one-time hint about adding the Korean keyboard was shown (R10.2).
    var keyboardHintShown: Bool {
        get {
            access(keyPath: \.keyboardHintShown)
            return defaults.bool(forKey: Key.keyboardHintShown)
        }
        set {
            withMutation(keyPath: \.keyboardHintShown) { defaults.set(newValue, forKey: Key.keyboardHintShown) }
        }
    }

    #if DEBUG
    /// The time-travel offset in seconds (R12.1), kept across launches. Read by `AppModel`.
    var debugClockOffset: TimeInterval {
        get {
            access(keyPath: \.debugClockOffset)
            return defaults.double(forKey: Key.debugClockOffset)
        }
        set {
            withMutation(keyPath: \.debugClockOffset) { defaults.set(newValue, forKey: Key.debugClockOffset) }
        }
    }
    #endif
}
