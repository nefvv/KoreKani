import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// R26 in the app: the list, its practice session, and when the "Üben" card appears.
@MainActor
@Suite("DifficultWordsTests")
struct DifficultWordsTests {
    private func model(due: Bool = false) -> AppModel {
        AppModel.preview(content: Fixture.content(itemsPerLevel: [10]), clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, content, now in
            var states = Fixture.states(content, level: 1, stage: 3, nextReview: now.addingTimeInterval(due ? -60 : 86_400))
            for index in states.indices {
                states[index].startedAt = now.addingTimeInterval(-30 * 86_400)
                states[index].correctResults = 3
            }
            states[4].incorrectResults = 2
            states[7].incorrectResults = 5
            store.overwrite(states, at: now)
        }
    }

    private let expected = [Fixture.itemID(level: 1, index: 7), Fixture.itemID(level: 1, index: 4)]

    @Test func mostMissedFirstAndPractisable() {
        let model = model()
        #expect(model.difficultWords.map(\.itemID) == expected)
        #expect(model.practiceCount(.difficult) == 2)
        // No recent lesson, nothing harvested: the difficult words alone bring up the "Üben" card.
        #expect(model.showsPractice)
        #expect(model.makePracticeSession(.difficult).totalItems == 2)
    }

    /// From "Fortschritt" they can be practised while reviews are due, without touching them.
    @Test func practiceChangesNothing() {
        let model = model(due: true)
        #expect(!model.showsPractice)
        let before = model.states
        var session = model.makePracticeSession(.difficult)
        #expect(session.totalItems == 2)
        while let question = session.current {
            session.submit(Fixture.correctAnswer(to: question))
            session.advance()
        }
        model.recordPracticeFinished()
        #expect(model.states == before)
    }
}
