#if DEBUG
import Foundation
import KoreanCore
import Testing
@testable import KoreKani

@MainActor
struct SettingsDebugTests {
    @Test func stepIntervals() {
        #expect(SettingsDebugTimeStep.allCases.map(\.interval) == [3600, 28_800, 86_400, 604_800])
    }

    @Test func offsetHours() {
        #expect(SettingsDebugTimeStep.hours(of: 0) == 0)
        #expect(SettingsDebugTimeStep.hours(of: 90_000) == 25)
    }

    @Test func timeTravelShiftsOffsetAndResets() {
        let model = AppModel.preview(defaults: Fixture.defaults())
        model.timeTravel(by: SettingsDebugTimeStep.day.interval)
        model.timeTravel(by: SettingsDebugTimeStep.hour.interval)
        #expect(SettingsDebugTimeStep.hours(of: model.clockOffset) == 25)
        model.resetClock()
        #expect(model.clockOffset == 0)
    }

    /// The readout the debug menu shows (T6.11): nothing while reminders are off, at most 7
    /// requests when on with words due, and nothing again after the debug reset.
    @Test func pendingReadoutFollowsRemindersAndReset() async {
        let content = Fixture.content(itemsPerLevel: [3])
        let model = AppModel.preview(content: content, clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, content, now in
            store.overwrite(Fixture.states(content, level: 1, stage: 2, nextReview: now), at: now)
        }
        #expect(await model.reminders.pendingDescriptions().isEmpty)

        await model.setRemindersEnabled(true)
        let pending = await model.reminders.pendingDescriptions()
        #expect((1...7).contains(pending.count))

        model.resetProgress()
        #expect(await model.reminders.pendingDescriptions().isEmpty)
        #expect(model.settings.remindersEnabled)
    }
}
#endif
