import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// R21 on a model: password flows, the emergency hour, reset, and the Shortcuts action's path.
@MainActor
struct AppModelLearningLockTests {
    private let date = Fixture.date
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private struct Setup {
        let model: AppModel
        let clock: FixedClock
        let passwords: InMemoryLockPasswordStore
    }

    /// Level 1 with 10 items: `due` of them due now, the rest lesson-ready.
    private func makeSetup(due: Int = 3) -> Setup {
        let content = Fixture.content(itemsPerLevel: [10])
        let clock = FixedClock(date)
        let passwords = InMemoryLockPasswordStore()
        let model = AppModel.preview(
            content: content, clock: clock, defaults: Fixture.defaults(), calendar: Self.calendar, lockPasswords: passwords
        ) { store, _, now in
            store.overwrite((0..<due).map {
                ItemState(itemID: Fixture.itemID(level: 1, index: $0), stage: 2, nextReviewAt: now.addingTimeInterval(-60))
            }, at: now)
        }
        return Setup(model: model, clock: clock, passwords: passwords)
    }

    private func answer(_ model: AppModel, _ index: Int) {
        model.save(ItemResult(itemID: Fixture.itemID(level: 1, index: index), stageBefore: 2, incorrectAnswers: 0))
    }

    // MARK: Turning on and off

    @Test func turningOnNeedsAFourCharacterPasswordAndStoresOnlyAHash() {
        let setup = makeSetup()
        let model = setup.model
        #expect(model.enableLock(password: "abc") == .tooShort)
        #expect(!model.settings.lockEnabled)
        #expect(model.enableLock(password: "abcd") == .ok)
        #expect(model.settings.lockEnabled)
        #expect(setup.passwords.verify("abcd"))
        #expect(model.lockGate.isActive)
    }

    @Test func turningOffNeedsThePasswordAndForgetsIt() {
        let setup = makeSetup()
        let model = setup.model
        _ = model.enableLock(password: "abcd")
        #expect(model.disableLock(password: "nope") == .wrongPassword)
        #expect(model.settings.lockEnabled)
        #expect(model.disableLock(password: "abcd") == .ok)
        #expect(!model.settings.lockEnabled)
        #expect(!setup.passwords.hasPassword)
        #expect(!model.lockGate.isActive)
    }

    @Test func withoutAStoredPasswordTheLockCanStillBeTurnedOff() {
        let setup = makeSetup()
        _ = setup.model.enableLock(password: "abcd")
        // E.g. a backup restored onto a new iPhone: the settings came back, the device-only
        // Keychain item did not. Nobody knows a password, so turning off must not need one.
        setup.passwords.deletePassword()
        #expect(setup.model.disableLock(password: "anything") == .ok)
        #expect(!setup.model.settings.lockEnabled)
        #expect(!setup.model.isLockActive())
    }

    @Test func startTimeAndPasswordChangesNeedThePassword() {
        let model = makeSetup().model
        _ = model.enableLock(password: "abcd")
        #expect(model.setLockStart(minutes: 420, password: "wrong") == .wrongPassword)
        #expect(model.settings.lockStartMinutes == 360)
        #expect(model.setLockStart(minutes: 420, password: "abcd") == .ok)
        #expect(model.settings.lockStartMinutes == 420)

        #expect(model.changeLockPassword(current: "wrong", new: "efgh") == .wrongPassword)
        #expect(model.changeLockPassword(current: "abcd", new: "xy") == .tooShort)
        #expect(model.changeLockPassword(current: "abcd", new: "efgh") == .ok)
        #expect(model.emergencyUnlock(password: "abcd") == .wrongPassword)
        #expect(model.emergencyUnlock(password: "efgh") == .ok)
    }

    @Test func aProgressResetTurnsTheLockOffAndDeletesThePassword() {
        let setup = makeSetup()
        _ = setup.model.enableLock(password: "abcd")
        #expect(setup.model.emergencyUnlock(password: "abcd") == .ok)
        setup.model.resetProgress()
        #expect(!setup.model.settings.lockEnabled)
        #expect(setup.model.settings.lockEmergencyUntil == nil)
        #expect(!setup.passwords.hasPassword)
        #expect(!setup.model.lockGate.isActive)
    }

    // MARK: Goal and action

    @Test func answeringReviewsMeetsTheGoalAndUnlocksAtOnce() {
        let model = makeSetup(due: 3).model
        _ = model.enableLock(password: "abcd")
        #expect(model.lockGate.remaining == .reviews(3))
        answer(model, 0)
        answer(model, 1)
        #expect(model.lockGate.isActive)
        #expect(model.lockGate.remaining == .reviews(1))
        answer(model, 2)
        #expect(model.lockGate.goalMet)
        #expect(!model.isLockActive())
    }

    @Test func skippingWordsDoesNotMeetTheGoal() {
        let model = makeSetup(due: 3).model
        _ = model.enableLock(password: "abcd")
        model.markKnown(itemID: Fixture.itemID(level: 1, index: 5))
        model.markLevelsKnown(through: 1)
        // The due reviews were harvested by the skip, so nothing is left to learn: no lock, but
        // also no "goal met" that skipping would have earned.
        #expect(model.lockGate.phase == .nothingToLearn)
    }

    @Test func lessonsMeetTheGoalWhenNothingIsDue() {
        let model = makeSetup(due: 0).model
        _ = model.enableLock(password: "abcd")
        #expect(model.lockGate.remaining == .lessons(5))
        for index in 0..<5 { model.passLesson(itemID: Fixture.itemID(level: 1, index: index)) }
        #expect(model.lockGate.goalMet)
    }

    @Test func vacationSwitchesTheLockOff() {
        let model = makeSetup().model
        _ = model.enableLock(password: "abcd")
        #expect(model.isLockActive())
        model.startVacation()
        #expect(!model.isLockActive())
        model.endVacation()
        #expect(model.isLockActive())
    }

    @Test func aNewDayOpensTheGoalAgain() {
        let setup = makeSetup(due: 1)
        _ = setup.model.enableLock(password: "abcd")
        answer(setup.model, 0)
        #expect(setup.model.lockGate.goalMet)
        // Next morning 07:00 UTC; the answered review is now due again.
        setup.clock.date = date.addingTimeInterval(21.5 * 3600)
        setup.model.makeAllDue()
        #expect(setup.model.lockGate.isActive)
    }

    // MARK: Sticky goal (R21.3, design §15)

    @Test func aClearedQueueStaysMetWhenNewReviewsFallDueTheSameDay() {
        let setup = makeSetup(due: 1)
        let model = setup.model
        _ = model.enableLock(password: "abcd")
        answer(model, 0)
        #expect(model.lockGate.goalMet)
        #expect(model.settings.lockGoalMetDayStart == model.lockGate.dayStart)
        // 14:30 the same day: the answered word is due again, nothing answered since.
        setup.clock.date = date.addingTimeInterval(5 * 3600)
        model.makeAllDue()
        #expect(model.dueCount == 1)
        #expect(model.lockGate.goalMet)
        #expect(LearningLockHomeCard.isVisible(model.lockGate))
        #expect(!model.isLockActive())
        // 05:59 next morning still belongs to the same lock day.
        setup.clock.date = date.addingTimeInterval(20.5 * 3600 - 60)
        #expect(!model.isLockActive())
        // From the next start time (06:00) the goal is open again.
        setup.clock.date = date.addingTimeInterval(21.5 * 3600)
        #expect(model.isLockActive())
        #expect(model.lockGate.remaining == .reviews(1))
    }

    @Test func passedLessonsStayMetWhenTheyFallDueLater() {
        let setup = makeSetup(due: 0)
        let model = setup.model
        _ = model.enableLock(password: "abcd")
        for index in 0..<5 { model.passLesson(itemID: Fixture.itemID(level: 1, index: index)) }
        #expect(model.lockGate.goalMet)
        // Stage 1 comes back after 4 hours: at 14:00 the five new words are due.
        setup.clock.date = Fixture.fourHoursAfterFullHour.addingTimeInterval(3600)
        #expect(!model.isLockActive())
        #expect(model.dueCount == 5)
        #expect(model.lockGate.goalMet)
    }

    @Test func aProgressResetForgetsTheMetGoal() {
        let setup = makeSetup(due: 1)
        _ = setup.model.enableLock(password: "abcd")
        answer(setup.model, 0)
        #expect(setup.model.settings.lockGoalMetDayStart != nil)
        setup.model.resetProgress()
        #expect(setup.model.settings.lockGoalMetDayStart == nil)
        // Turned on again the same day, the fresh start has its goal open (lessons are ready).
        #expect(setup.model.enableLock(password: "efgh") == .ok)
        #expect(setup.model.isLockActive())
    }

    // MARK: Emergency

    @Test func emergencyUnlockSilencesTheActionForAnHourAndIsCounted() {
        let setup = makeSetup()
        let model = setup.model
        _ = model.enableLock(password: "abcd")
        #expect(model.emergencyUnlock(password: "nope") == .wrongPassword)
        #expect(model.lockEmergencyCountThisWeek == 0)
        #expect(model.isLockActive())

        #expect(model.emergencyUnlock(password: "abcd") == .ok)
        #expect(!model.isLockActive())
        #expect(model.lockGate.emergencyRunning)
        #expect(model.lockEmergencyCountThisWeek == 1)

        setup.clock.date = date.addingTimeInterval(3599)
        #expect(!model.isLockActive())
        setup.clock.date = date.addingTimeInterval(3600)
        #expect(model.isLockActive())
    }

    @Test func theWeeklyCountStartsOverWithTheCalendarWeek() {
        let setup = makeSetup()
        let model = setup.model
        _ = model.enableLock(password: "abcd")
        _ = model.emergencyUnlock(password: "abcd")
        _ = model.emergencyUnlock(password: "abcd")
        #expect(model.lockEmergencyCountThisWeek == 2)
        setup.clock.date = date.addingTimeInterval(7 * 86_400)
        model.refresh()
        #expect(model.lockEmergencyCountThisWeek == 0)
    }

    // MARK: Shortcuts action

    @Test func theIntentAnswersWithTheGateOfTheLiveModel() async throws {
        let setup = makeSetup(due: 1)
        let provider = LearningLockModelProvider.shared
        provider.model = setup.model
        defer { provider.model = nil }
        _ = setup.model.enableLock(password: "abcd")

        // Outside iOS' perform flow the dependency has to be set by hand.
        let intent = LearningLockActiveIntent()
        intent.provider = provider
        #expect(try await intent.perform().value == true)
        answer(setup.model, 0)
        #expect(try await intent.perform().value == false)
        #expect(!LearningLockActiveIntent.openAppWhenRun)
    }

    @Test func withoutAModelTheActionFailsOpen() {
        let provider = LearningLockModelProvider()
        #expect(!provider.isLockActive())
    }

    // MARK: Prompts

    @Test func theSetUpPromptNeedsTheSamePasswordTwice() {
        let model = makeSetup().model
        var form = LockPasswordForm(kind: .setUp, startTime: date)
        #expect(!form.isComplete)
        form.password = "abcd"
        form.repeated = "abce"
        #expect(form.isComplete)
        #expect(form.submit(on: model) == .mismatch)
        #expect(!model.settings.lockEnabled)
        form.repeated = "abcd"
        #expect(form.submit(on: model) == nil)
        #expect(model.settings.lockEnabled)
        var short = LockPasswordForm(kind: .setUp, startTime: date)
        short.password = "ab"
        short.repeated = "ab"
        #expect(short.submit(on: makeSetup().model) == .tooShort)
    }

    @Test func aWrongPasswordIsReportedAndChangesNothing() {
        let model = makeSetup().model
        _ = model.enableLock(password: "abcd")
        var form = LockPasswordForm(kind: .emergency, startTime: date)
        form.password = "zzzz"
        #expect(form.submit(on: model) == .wrongPassword)
        #expect(!model.lockGate.emergencyRunning)
        form.password = "abcd"
        #expect(form.submit(on: model) == nil)
        #expect(model.lockGate.emergencyRunning)
    }

    @Test func theStartTimePromptSavesThePickedTime() {
        let model = makeSetup().model
        _ = model.enableLock(password: "abcd")
        let picked = Self.calendar.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 7, minute: 15))!
        var form = LockPasswordForm(kind: .changeStart, startTime: picked)
        form.password = "abcd"
        #expect(form.submit(on: model) == nil)
        #expect(model.settings.lockStartMinutes == 7 * 60 + 15)
    }
}
