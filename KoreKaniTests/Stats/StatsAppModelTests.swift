import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// R23, R24 in the app: the streak follows lessons, reviews and practice, and a reset clears it.
@MainActor
@Suite("StatsAppModelTests")
struct StatsAppModelTests {
    private let day: TimeInterval = 86_400

    private func makeModel(
        clock: FixedClock = FixedClock(Fixture.date),
        defaults: UserDefaults = Fixture.defaults(),
        setup: (ProgressStore, Content, Date) -> Void = { _, _, _ in }
    ) -> AppModel {
        AppModel.preview(content: Fixture.content(itemsPerLevel: [10]), clock: clock, defaults: defaults, setup: setup)
    }

    @Test func lessonReviewAndPracticeExtendTheStreak() {
        let clock = FixedClock(Fixture.date)
        let model = makeModel(clock: clock)
        #expect(model.streak.days == 0)

        model.passLesson(itemID: Fixture.itemID(level: 1, index: 0))
        #expect(model.streak.days == 1)

        clock.advance(by: day)
        model.refresh()
        #expect(!model.streak.isActiveToday)
        model.save(ItemResult(itemID: Fixture.itemID(level: 1, index: 0), stageBefore: 1, incorrectAnswers: 0))
        #expect(model.streak.days == 2)

        clock.advance(by: day)
        model.recordPracticeFinished()
        #expect(model.streak.days == 3)
        #expect(model.settings.practiceDays.count == 1)
    }

    @Test func activeDaysSurviveARelaunch() {
        let defaults = Fixture.defaults()
        let model = makeModel(defaults: defaults) { store, _, now in
            store.passLesson(itemID: Fixture.itemID(level: 1, index: 0), at: now)
        }
        #expect(model.streak.days == 1)
    }

    @Test func refreshDoesNotReadTheActiveDaysAgain() throws {
        let content = Fixture.content(itemsPerLevel: [10])
        let store = try Fixture.store(content)
        let model = AppModel(
            content: content, store: store, clock: FixedClock(Fixture.date),
            settings: AppSettings(defaults: Fixture.defaults()), reminders: InMemoryReminderScheduler(),
            keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: true), randomSource: SeededGenerator(seed: 1)
        )
        model.start()
        store.passLesson(itemID: Fixture.itemID(level: 1, index: 0), at: Fixture.date)
        model.refresh()
        #expect(model.streak.days == 0)
    }

    @Test func vacationIsRememberedAndResetClearsEverything() {
        let clock = FixedClock(Fixture.date)
        let model = makeModel(clock: clock)
        model.recordPracticeFinished()
        model.startVacation()
        clock.advance(by: 10 * day)
        model.endVacation()
        #expect(model.settings.vacationPeriods == [DateInterval(start: Fixture.date, end: clock.now())])
        #expect(model.streak.days == 1)
        #expect(model.streak.freezes == 3)

        model.resetProgress()
        #expect(model.streak.days == 0)
        #expect(model.activeDays.isEmpty)
        #expect(model.settings.practiceDays.isEmpty)
        #expect(model.settings.vacationPeriods.isEmpty)
    }

    @Test func storeHistoryCountsReviewsAndOldLogsButNotSkips() throws {
        let content = Fixture.content(itemsPerLevel: [10])
        let store = try Fixture.store(content)
        store.reconcile(at: Fixture.date)
        for (from, to) in [(3, 4), (0, 9)] {
            let log = ReviewLog()
            log.reviewedAt = Fixture.date.addingTimeInterval(TimeInterval(-from) * day)
            log.fromStage = from
            log.toStage = to
            store.context.insert(log)
        }
        store.markKnown(itemIDs: [Fixture.itemID(level: 1, index: 1)], at: Fixture.date)
        #expect(store.historyLogs().count == 3)
        #expect(store.activeDates() == [Fixture.date.addingTimeInterval(-3 * day)])
        store.passLesson(itemID: Fixture.itemID(level: 1, index: 0), at: Fixture.date)
        #expect(store.lessonDates() == [Fixture.date])
        #expect(store.activeDates().count == 2)
    }

    @Test func steadyProfileHasAStreakAndAHistory() throws {
        let model = try TestProfileLaunch.makeModel(
            .steady, clock: FixedClock(AppModel.previewDate), defaults: Fixture.defaults(),
            keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: true), randomSource: SeededGenerator(seed: 1)
        )
        model.start()
        #expect(model.streak.days >= 7)
        let history = model.progressHistory()
        #expect(history.days.count > 60)
        #expect(history.days.last?.finished == model.finishedWordCount)
        #expect(history.last(30).filter { $0.reviews > 0 }.count > 20)
    }
}
