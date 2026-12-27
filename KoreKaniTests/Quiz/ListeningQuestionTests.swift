import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// R25.2: listening questions need the setting and a Korean voice.
@MainActor
@Suite("ListeningQuestionTests")
struct ListeningQuestionTests {
    /// The number of listening questions in a session over 30 words at stage 5.
    private func heard(setting: Bool, canSpeak: Bool, practice: Bool = false) -> Int {
        let model = AppModel.preview(content: Fixture.content(itemsPerLevel: [30]), clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, content, now in
            store.overwrite(Fixture.states(content, level: 1, stage: 5, nextReview: now), at: now)
        }
        model.settings.listening = setting
        var session = practice
            ? model.makePracticeSession(.recentLessons, canSpeak: canSpeak)
            : model.makeReviewSession(canSpeak: canSpeak)
        var count = 0
        while let question = session.current {
            if question.isListening {
                count += 1
                #expect(question.facet == .meaning)
            }
            session.submit(Fixture.correctAnswer(to: question))
            session.advance()
        }
        return count
    }

    @Test func onlyWithTheSettingAndAVoice() {
        #expect(!AppSettings(defaults: Fixture.defaults()).listening)
        #expect((4...26).contains(heard(setting: true, canSpeak: true)))
        #expect(heard(setting: true, canSpeak: true, practice: true) > 0)
        #expect(heard(setting: true, canSpeak: false) == 0)
        #expect(heard(setting: false, canSpeak: true) == 0)
    }
}
