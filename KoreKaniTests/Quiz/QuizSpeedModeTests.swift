import Testing
import KoreanCore
@testable import KoreKani

@Suite("QuizSpeedModeTests")
@MainActor
struct QuizSpeedModeTests {
    private func notice(
        enabled: Bool = true, previous: AnswerOutcome? = nil, outcome: AnswerOutcome? = .correct,
        change: StageChange? = nil, showsStage: Bool = true
    ) -> QuizSpeedNotice? {
        QuizSpeedMode.notice(enabled: enabled, previous: previous, outcome: outcome, stageChange: change, showsStage: showsStage)
    }

    @Test func plainCorrectContinuesWithPlainNotice() {
        #expect(notice() == .plain)
    }

    @Test func movingUpAndDownShowTheNewStage() {
        let up = StageChange(from: 1, to: 2)
        let down = StageChange(from: 6, to: 5)
        #expect(notice(change: up) == .moved(up))
        #expect(notice(change: down) == .moved(down))
    }

    @Test func unchangedStageIsPlain() {
        #expect(notice(change: StageChange(from: 3, to: 3)) == .plain)
    }

    @Test func lessonQuizAndPracticeAreAlwaysPlain() {
        #expect(notice(change: StageChange(from: 0, to: 1), showsStage: false) == .plain)
    }

    @Test func otherOutcomesDoNotContinue() {
        #expect(notice(outcome: .wrong(diff: nil)) == nil)
        #expect(notice(outcome: .correctWithTypo(matched: "Wasser")) == nil)
        #expect(notice(outcome: .wrongScript) == nil)
        #expect(notice(outcome: .otherItem(hint: "ich")) == nil)
        #expect(notice(outcome: nil) == nil)
    }

    @Test func markingWrongAsCorrectDoesNotContinue() {
        #expect(notice(previous: .wrong(diff: nil)) == nil)
    }

    @Test func speedModeOffNeverContinues() {
        #expect(notice(enabled: false) == nil)
    }

    @Test func noticeStaysAboutOneAndAHalfSeconds() {
        #expect(QuizSpeedMode.noticeDuration == .milliseconds(1500))
    }
}
