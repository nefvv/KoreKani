import Foundation
import Observation

/// How Recall answers are given (design §5, R8.1, R10.5).
enum KoreanInputMode: String, CaseIterable, Sendable {
    /// Typing when a Korean keyboard is active, otherwise syllable tiles (R10.1).
    case auto
    /// Always syllable tiles ("Immer Silbenbausteine").
    case tiles
    /// Typing at every stage that asks Recall ("Immer Tastatur"), as long as a Korean keyboard
    /// is active; tiles otherwise, with the hint of R10.2.
    case keyboard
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
        static let alwaysWrite = "settings.alwaysWrite"
        static let listening = "settings.listening"
        static let gapSentences = "settings.gapSentences"
        static let sounds = "settings.sounds"
        static let soundsWhenMuted = "settings.soundsWhenMuted"
        static let haptics = "settings.haptics"
        static let showsMascot = "settings.showsMascot"
        static let blossoms = "state.blossoms"
        static let lastBackupAt = "state.lastBackupAt"
        static let remindersEnabled = "settings.remindersEnabled"
        static let reminderMinutes = "settings.reminderMinutes"
        static let autoPlayAudio = "settings.autoPlayAudio"
        static let speedMode = "settings.speedMode"
        static let voice = "settings.voice"
        static let theme = "settings.theme"
        static let koreanFont = "settings.koreanFont"
        static let vacationStart = "settings.vacationStart"
        static let practiceDays = "state.practiceDays"
        static let playedStories = "state.playedStories"
        static let vacationPeriods = "state.vacationPeriods"
        static let lockEnabled = "settings.lockEnabled"
        static let lockStartMinutes = "settings.lockStartMinutes"
        static let lockEmergencyUntil = "state.lockEmergencyUntil"
        static let lockEmergencyLog = "state.lockEmergencyLog"
        static let lockGoalMetDayStart = "state.lockGoalMetDayStart"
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

    /// "Nochmal tippen erlauben" (R5.11). Default on.
    var allowCorrection: Bool {
        get {
            access(keyPath: \.allowCorrection)
            return defaults.object(forKey: Key.allowCorrection) as? Bool ?? true
        }
        set {
            withMutation(keyPath: \.allowCorrection) { defaults.set(newValue, forKey: Key.allowCorrection) }
        }
    }

    /// "Immer schreiben" (R10.6): every answer is typed from the first word on. Default off.
    var alwaysWrite: Bool {
        get {
            access(keyPath: \.alwaysWrite)
            return defaults.bool(forKey: Key.alwaysWrite)
        }
        set {
            withMutation(keyPath: \.alwaysWrite) { defaults.set(newValue, forKey: Key.alwaysWrite) }
        }
    }

    /// "Hörfragen" (R25.2): some Meaning questions are heard, not read. Default off.
    var listening: Bool {
        get {
            access(keyPath: \.listening)
            return defaults.bool(forKey: Key.listening)
        }
        set {
            withMutation(keyPath: \.listening) { defaults.set(newValue, forKey: Key.listening) }
        }
    }

    /// "Lückensätze" (R28.2): some Recall questions show the example sentence with a gap. Default on.
    var gapSentences: Bool {
        get {
            access(keyPath: \.gapSentences)
            return defaults.object(forKey: Key.gapSentences) == nil ? true : defaults.bool(forKey: Key.gapSentences)
        }
        set {
            withMutation(keyPath: \.gapSentences) { defaults.set(newValue, forKey: Key.gapSentences) }
        }
    }

    /// "Töne" (R29.3): right, wrong and tap sounds. Default on.
    var sounds: Bool {
        get {
            access(keyPath: \.sounds)
            return defaults.object(forKey: Key.sounds) == nil ? true : defaults.bool(forKey: Key.sounds)
        }
        set {
            withMutation(keyPath: \.sounds) { defaults.set(newValue, forKey: Key.sounds) }
        }
    }

    /// "Auch bei stummem iPhone" (R29.4): the sounds ignore the silent switch. Default on.
    var soundsWhenMuted: Bool {
        get {
            access(keyPath: \.soundsWhenMuted)
            return defaults.object(forKey: Key.soundsWhenMuted) == nil ? true : defaults.bool(forKey: Key.soundsWhenMuted)
        }
        set {
            withMutation(keyPath: \.soundsWhenMuted) { defaults.set(newValue, forKey: Key.soundsWhenMuted) }
        }
    }

    /// "Vibration" (R29.3). Default on.
    var haptics: Bool {
        get {
            access(keyPath: \.haptics)
            return defaults.object(forKey: Key.haptics) == nil ? true : defaults.bool(forKey: Key.haptics)
        }
        set {
            withMutation(keyPath: \.haptics) { defaults.set(newValue, forKey: Key.haptics) }
        }
    }

    /// "Maskottchen zeigen" (R30.3). Default on.
    var showsMascot: Bool {
        get {
            access(keyPath: \.showsMascot)
            return defaults.object(forKey: Key.showsMascot) == nil ? true : defaults.bool(forKey: Key.showsMascot)
        }
        set {
            withMutation(keyPath: \.showsMascot) { defaults.set(newValue, forKey: Key.showsMascot) }
        }
    }

    /// "Blüten" collected in the games (R31.5). Part of the backup and of the progress reset.
    var blossoms: Int {
        get {
            access(keyPath: \.blossoms)
            return defaults.integer(forKey: Key.blossoms)
        }
        set {
            withMutation(keyPath: \.blossoms) { defaults.set(newValue, forKey: Key.blossoms) }
        }
    }

    /// When the progress was last saved as a file (R27.4); nil when never.
    var lastBackupAt: Date? {
        get {
            access(keyPath: \.lastBackupAt)
            return defaults.object(forKey: Key.lastBackupAt) as? Date
        }
        set {
            withMutation(keyPath: \.lastBackupAt) {
                if let newValue { defaults.set(newValue, forKey: Key.lastBackupAt) }
                else { defaults.removeObject(forKey: Key.lastBackupAt) }
            }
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

    /// "Stimme" (R19.1). Default alternating; an unknown stored value counts as the default.
    var voice: VoicePreference {
        get {
            access(keyPath: \.voice)
            return defaults.string(forKey: Key.voice).flatMap(VoicePreference.init(rawValue:)) ?? .alternating
        }
        set {
            withMutation(keyPath: \.voice) { defaults.set(newValue.rawValue, forKey: Key.voice) }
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

    /// The design (R22.1). Default Garten; an unknown stored value counts as the default.
    var theme: ThemeID {
        get {
            access(keyPath: \.theme)
            return defaults.string(forKey: Key.theme).flatMap(ThemeID.init(rawValue:)) ?? .standard
        }
        set {
            withMutation(keyPath: \.theme) { defaults.set(newValue.rawValue, forKey: Key.theme) }
        }
    }

    /// The Korean font (R22.4). Default Standard; an unknown stored value counts as the default.
    var koreanFont: KoreanFont {
        get {
            access(keyPath: \.koreanFont)
            return defaults.string(forKey: Key.koreanFont).flatMap(KoreanFont.init(rawValue:)) ?? .standard
        }
        set {
            withMutation(keyPath: \.koreanFont) { defaults.set(newValue.rawValue, forKey: Key.koreanFont) }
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

    /// One finished practice session per day (R23.1): the store saves nothing for practice.
    /// Written by `AppModel` only; cleared by a progress reset.
    var practiceDays: [Date] {
        get {
            access(keyPath: \.practiceDays)
            return defaults.array(forKey: Key.practiceDays) as? [Date] ?? []
        }
        set {
            withMutation(keyPath: \.practiceDays) { defaults.set(newValue, forKey: Key.practiceDays) }
        }
    }

    /// Stories of "Lückentext" the learner has played, the latest last (R31.9). Cleared by a progress reset.
    var playedStories: [String] {
        get {
            access(keyPath: \.playedStories)
            return defaults.stringArray(forKey: Key.playedStories) ?? []
        }
        set {
            withMutation(keyPath: \.playedStories) { defaults.set(newValue, forKey: Key.playedStories) }
        }
    }

    /// Ended vacations (R23.4), stored as [start, end] pairs. Written by `AppModel` only;
    /// cleared by a progress reset.
    var vacationPeriods: [DateInterval] {
        get {
            access(keyPath: \.vacationPeriods)
            let pairs = defaults.array(forKey: Key.vacationPeriods) as? [[Date]] ?? []
            return pairs.compactMap { pair in
                pair.count == 2 && pair[0] <= pair[1] ? DateInterval(start: pair[0], end: pair[1]) : nil
            }
        }
        set {
            withMutation(keyPath: \.vacationPeriods) {
                defaults.set(newValue.map { [$0.start, $0.end] }, forKey: Key.vacationPeriods)
            }
        }
    }

    /// "Lern-Sperre" (R21.1, design §15). Default off. Only `AppModel` writes it (it also keeps the
    /// password in step).
    var lockEnabled: Bool {
        get {
            access(keyPath: \.lockEnabled)
            return defaults.bool(forKey: Key.lockEnabled)
        }
        set {
            withMutation(keyPath: \.lockEnabled) { defaults.set(newValue, forKey: Key.lockEnabled) }
        }
    }

    /// When the Lern-Sperre day starts, in minutes after midnight. Default 360 (06:00).
    var lockStartMinutes: Int {
        get {
            access(keyPath: \.lockStartMinutes)
            return defaults.object(forKey: Key.lockStartMinutes) as? Int ?? 360
        }
        set {
            withMutation(keyPath: \.lockStartMinutes) { defaults.set(newValue, forKey: Key.lockStartMinutes) }
        }
    }

    /// The running emergency unlock ends at this time (R21.4); nil when there is none.
    var lockEmergencyUntil: Date? {
        get {
            access(keyPath: \.lockEmergencyUntil)
            return defaults.object(forKey: Key.lockEmergencyUntil) as? Date
        }
        set {
            withMutation(keyPath: \.lockEmergencyUntil) {
                if let newValue { defaults.set(newValue, forKey: Key.lockEmergencyUntil) }
                else { defaults.removeObject(forKey: Key.lockEmergencyUntil) }
            }
        }
    }

    /// When emergency unlocks were used, for the weekly count (R21.1).
    var lockEmergencyLog: [Date] {
        get {
            access(keyPath: \.lockEmergencyLog)
            return defaults.array(forKey: Key.lockEmergencyLog) as? [Date] ?? []
        }
        set {
            withMutation(keyPath: \.lockEmergencyLog) { defaults.set(newValue, forKey: Key.lockEmergencyLog) }
        }
    }

    /// The day start (`LockGate.dayStart`) of the day whose goal was met (R21.3 sticky goal,
    /// design §15): while it is the current day start, the goal stays met. Written by `AppModel`
    /// only; nil after a progress reset.
    var lockGoalMetDayStart: Date? {
        get {
            access(keyPath: \.lockGoalMetDayStart)
            return defaults.object(forKey: Key.lockGoalMetDayStart) as? Date
        }
        set {
            withMutation(keyPath: \.lockGoalMetDayStart) {
                if let newValue { defaults.set(newValue, forKey: Key.lockGoalMetDayStart) }
                else { defaults.removeObject(forKey: Key.lockGoalMetDayStart) }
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
