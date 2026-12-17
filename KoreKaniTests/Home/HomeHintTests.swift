import Foundation
import Testing
import KoreanCore
@testable import KoreKani

/// R2.6 / R2.7 hints and the R2.8 forecast text choice.
@MainActor
struct HomeHintTests {
    private let date = Fixture.date

    private func model(items: Int, stage: Int, overdue: Bool) -> AppModel {
        let content = Fixture.content(itemsPerLevel: [items])
        return AppModel.preview(content: content, clock: FixedClock(date), defaults: Fixture.defaults()) { store, content, now in
            let next = now.addingTimeInterval(overdue ? -3600 : 5 * 86_400)
            store.overwrite(content.allItems.map { ItemState(itemID: $0.id, stage: stage, nextReviewAt: next) }, at: now)
        }
    }

    @Test func backlogHintFromHundredDueOn() {
        let ninetyNine = model(items: 99, stage: 5, overdue: true)
        #expect(!ninetyNine.showsBacklogHint)
        #expect(ninetyNine.homeHint == nil)
        let hundred = model(items: 100, stage: 5, overdue: true)
        #expect(hundred.showsBacklogHint)
        #expect(hundred.homeHint == .backlog(100))
    }

    @Test func backlogReplacesOverloadHintNeverBoth() {
        // 120 items in stages 1-4, all due: both conditions hold, only the pile hint shows.
        let both = model(items: 120, stage: 2, overdue: true)
        #expect(both.showsOverloadHint)
        #expect(both.homeHint == .backlog(120))
        // Many early items but not due: the R2.6 hint.
        let early = model(items: 120, stage: 2, overdue: false)
        #expect(early.homeHint == .overload)
    }

    @Test func backlogHintHiddenOnVacation() {
        let m = model(items: 150, stage: 5, overdue: true)
        #expect(m.homeHint == .backlog(150))
        m.startVacation()
        #expect(!m.showsBacklogHint)
        #expect(m.homeHint == nil)
    }

    @Test func backlogPreviewShowsThePileHint() {
        let m = AppModel.backlog
        #expect(m.showsBacklogHint)
        #expect(m.forecast.dueNow == m.dueCount)
    }

    @Test func forecastNoteChoices() {
        #expect(HomeForecastNote(dueNow: 0, scheduledIn24h: 0) == .empty)
        #expect(HomeForecastNote(dueNow: 250, scheduledIn24h: 0) == .dueNowOnly(250))
        #expect(HomeForecastNote(dueNow: 0, scheduledIn24h: 3) == .chart)
        #expect(HomeForecastNote(dueNow: 12, scheduledIn24h: 3) == .chart)
    }

    @Test func wordListOpensOnceAtTheCurrentLevel() {
        let m = AppModel.everythingLearned
        #expect(m.currentLevel == m.content.lastLevelNumber)
        #expect(!m.didOpenWordList)
    }
}
