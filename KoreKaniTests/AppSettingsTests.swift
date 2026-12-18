import Foundation
import Observation
import Testing
@testable import KoreKani

/// T5.3: `AppSettings` over `UserDefaults(suiteName:)`.
@MainActor
struct AppSettingsTests {
    @Test func defaults() {
        let settings = AppSettings(defaults: Fixture.defaults())
        #expect(settings.lessonBatchSize == 5)
        #expect(settings.koreanInput == .auto)
        #expect(settings.allowCorrection)
        #expect(!settings.remindersEnabled)
        #expect(settings.reminderMinutes == 1080)
        #expect(!settings.onboardingDone)
        #expect(!settings.keyboardHintShown)
    }

    @Test func autoPlayDefaultsOnAndSpeedModeOffAndPersist() {
        let defaults = Fixture.defaults()
        let settings = AppSettings(defaults: defaults)
        #expect(settings.autoPlayAudio)
        #expect(!settings.speedMode)
        settings.autoPlayAudio = false
        settings.speedMode = true
        let reloaded = AppSettings(defaults: defaults)
        #expect(!reloaded.autoPlayAudio)
        #expect(reloaded.speedMode)
        #expect(defaults.bool(forKey: "settings.speedMode"))
    }

    /// Launch arguments (`-settings.autoPlayAudio NO`) arrive as strings, not as Bool.
    @Test func autoPlayReadsStringValuesFromLaunchArguments() {
        let defaults = Fixture.defaults()
        defaults.set("NO", forKey: "settings.autoPlayAudio")
        #expect(!AppSettings(defaults: defaults).autoPlayAudio)
        defaults.set("YES", forKey: "settings.autoPlayAudio")
        #expect(AppSettings(defaults: defaults).autoPlayAudio)
    }

    @Test func valuesPersistAcrossInstances() {
        let defaults = Fixture.defaults()
        let settings = AppSettings(defaults: defaults)
        settings.lessonBatchSize = 8
        settings.koreanInput = .tiles
        settings.allowCorrection = false
        settings.remindersEnabled = true
        settings.reminderMinutes = 7 * 60
        settings.onboardingDone = true
        settings.keyboardHintShown = true

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.lessonBatchSize == 8)
        #expect(reloaded.koreanInput == .tiles)
        #expect(!reloaded.allowCorrection)
        #expect(reloaded.remindersEnabled)
        #expect(reloaded.reminderMinutes == 420)
        #expect(reloaded.onboardingDone)
        #expect(reloaded.keyboardHintShown)
        #expect(defaults.string(forKey: "settings.koreanInput") == "tiles")
        #expect(defaults.integer(forKey: "settings.lessonBatchSize") == 8)
    }

    @Test func changeNotifiesObservers() {
        let settings = AppSettings(defaults: Fixture.defaults())
        let changed = Flag()
        withObservationTracking {
            _ = settings.lessonBatchSize
        } onChange: {
            changed.set()
        }
        #expect(!changed.value)
        settings.lessonBatchSize = 10
        #expect(changed.value)
    }

    @Test func unrelatedChangeDoesNotNotify() {
        let settings = AppSettings(defaults: Fixture.defaults())
        let changed = Flag()
        withObservationTracking {
            _ = settings.remindersEnabled
        } onChange: {
            changed.set()
        }
        settings.reminderMinutes = 600
        #expect(!changed.value)
    }
}

/// A thread-safe flag for `onChange` closures, which must be `@Sendable`.
private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var storage = false

    var value: Bool { lock.withLock { storage } }

    func set() {
        lock.withLock { storage = true }
    }
}

/// R19.1: the "Stimme" setting.
@MainActor
struct VoiceSettingTests {
    @Test func defaultsToAlternatingAndPersists() {
        let defaults = Fixture.defaults()
        let settings = AppSettings(defaults: defaults)
        #expect(settings.voice == .alternating)
        settings.voice = .male
        #expect(AppSettings(defaults: defaults).voice == .male)
        #expect(defaults.string(forKey: "settings.voice") == "male")
    }

    @Test func unknownStoredValueCountsAsDefault() {
        let defaults = Fixture.defaults()
        defaults.set("robot", forKey: "settings.voice")
        #expect(AppSettings(defaults: defaults).voice == .alternating)
    }
}
