import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// R17 / design §12: vacation mode on an in-memory store with a movable clock.
@MainActor
struct AppModelVacationTests {
    private let date = Fixture.date
    private let day: TimeInterval = 86_400

    private struct Setup {
        let model: AppModel
        let clock: FixedClock
        let reminders: InMemoryReminderScheduler
        let defaults: UserDefaults
    }

    /// Level 1 with 10 items: two due, two later, one at stage 9, five lesson-ready.
    private func makeSetup(reminders enabled: Bool = true) -> Setup {
        let content = Fixture.content(itemsPerLevel: [10])
        let clock = FixedClock(date)
        let reminders = InMemoryReminderScheduler()
        let defaults = Fixture.defaults()
        let model = AppModel.preview(content: content, clock: clock, defaults: defaults, reminders: reminders) { store, _, _ in
            let id = { Fixture.itemID(level: 1, index: $0) }
            store.overwrite([
                ItemState(itemID: id(0), stage: 2, nextReviewAt: date.addingTimeInterval(-3600)),
                ItemState(itemID: id(1), stage: 3, nextReviewAt: date),
                ItemState(itemID: id(2), stage: 4, nextReviewAt: date.addingTimeInterval(5 * 3600)),
                ItemState(itemID: id(3), stage: 5, nextReviewAt: date.addingTimeInterval(2 * 86_400)),
                ItemState(itemID: id(4), stage: 9, burnedAt: date),
            ], at: date)
        }
        model.settings.remindersEnabled = enabled
        model.remindersSettingsChanged()
        return Setup(model: model, clock: clock, reminders: reminders, defaults: defaults)
    }

    private func nextReviews(_ model: AppModel) -> [String: Date?] {
        Dictionary(uniqueKeysWithValues: model.states.map { ($0.itemID, $0.nextReviewAt) })
    }

    @Test func nothingIsOfferedWhileOnVacation() {
        let setup = makeSetup()
        let model = setup.model
        #expect(model.dueCount == 2)
        #expect(!setup.reminders.pending.isEmpty)

        model.startVacation()

        #expect(model.isOnVacation)
        #expect(model.dueCount == 0)
        #expect(model.homeAction == .vacation(since: date))
        #expect(model.forecast.dueNow == 0)
        #expect(model.forecast.buckets.reduce(0) { $0 + $1.count } == 0)
        #expect(!model.showsPractice)
        #expect(!model.showsSecondaryLessons)
        #expect(model.lessonReadyCount == 5)
        #expect(model.lessonBatch().isEmpty)
        #expect(model.makeReviewSession().totalItems == 0)
    }

    @Test func remindersAreScheduledDisabledWhileOnVacation() {
        let setup = makeSetup()
        #expect(!setup.reminders.pending.isEmpty)

        setup.model.startVacation()
        #expect(setup.reminders.pending.isEmpty)

        // Any later reschedule (background, settings change, Wörter tab, launch) stays disabled.
        setup.model.appDidEnterBackground()
        setup.model.remindersSettingsChanged()
        setup.model.relearn(itemID: Fixture.itemID(level: 1, index: 4))
        setup.model.markKnown(itemID: Fixture.itemID(level: 1, index: 0))
        setup.model.start()
        #expect(setup.reminders.pending.isEmpty)
        #expect(setup.model.dueCount == 0)

        setup.model.endVacation()
        #expect(!setup.reminders.pending.isEmpty)
    }

    @Test func endingShiftsEveryReviewByTheVacationLength() {
        let setup = makeSetup()
        let model = setup.model
        let before = nextReviews(model)
        let stages = model.states.map(\.stage)

        model.startVacation()
        setup.clock.date = (date.addingTimeInterval(3 * day))
        model.refresh()
        model.endVacation()

        #expect(!model.isOnVacation)
        #expect(setup.defaults.object(forKey: "settings.vacationStart") == nil)
        let after = nextReviews(model)
        for (id, old) in before {
            if let old {
                #expect(after[id] == old.addingTimeInterval(3 * day))
            } else {
                #expect(after[id] == .some(nil))
            }
        }
        #expect(model.states.map(\.stage) == stages)
        // Only the two reviews that were due before the vacation are due; nothing became due.
        #expect(model.dueCount == 2)
        #expect(model.states.filter { $0.stage == 9 }.allSatisfy { $0.nextReviewAt == nil })
        #expect(model.homeAction == .reviews(count: 2))
    }

    @Test func clockMovedBackShiftsByZero() {
        let setup = makeSetup()
        let before = nextReviews(setup.model)
        setup.model.startVacation()
        setup.clock.date = (date.addingTimeInterval(-day))
        setup.model.endVacation()
        #expect(nextReviews(setup.model) == before)
        #expect(!setup.model.isOnVacation)
    }

    @Test func startingTwiceKeepsTheFirstStart() {
        let setup = makeSetup()
        setup.model.startVacation()
        setup.clock.date = (date.addingTimeInterval(day))
        setup.model.startVacation()
        #expect(setup.model.settings.vacationStart == date)
    }

    @Test func resetClearsVacationWithoutShifting() {
        let setup = makeSetup()
        setup.model.startVacation()
        setup.clock.date = (date.addingTimeInterval(2 * day))
        setup.model.resetProgress()
        #expect(!setup.model.isOnVacation)
        #expect(setup.model.settings.vacationStart == nil)
        #expect(setup.model.lessonReadyCount == 10)
        #expect(setup.model.dueCount == 0)
    }

    @Test func endingTwiceShiftsOnce() {
        let setup = makeSetup()
        let before = nextReviews(setup.model)
        setup.model.startVacation()
        setup.clock.date = date.addingTimeInterval(2 * day)
        setup.model.endVacation()
        setup.model.endVacation()
        let after = nextReviews(setup.model)
        for (id, old) in before {
            if let old { #expect(after[id] == old.addingTimeInterval(2 * day)) }
        }
    }

    /// R17.2: the hint asks for reviews, which are paused.
    @Test func overloadHintIsHiddenWhileOnVacation() {
        let content = Fixture.content(itemsPerLevel: [60])
        let model = AppModel.preview(content: content, clock: FixedClock(date), defaults: Fixture.defaults()) { store, content, now in
            store.overwrite(content.allItems.map { ItemState(itemID: $0.id, stage: 2, nextReviewAt: now.addingTimeInterval(3600)) }, at: now)
        }
        #expect(model.showsOverloadHint)
        model.startVacation()
        #expect(!model.showsOverloadHint)
        model.endVacation()
        #expect(model.showsOverloadHint)
    }

    @Test func stateSurvivesRelaunch() {
        let setup = makeSetup()
        setup.model.startVacation()
        let relaunched = AppSettings(defaults: setup.defaults)
        #expect(relaunched.vacationStart == date)
    }
}
