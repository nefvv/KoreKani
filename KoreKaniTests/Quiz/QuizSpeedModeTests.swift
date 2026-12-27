import Testing
import KoreanCore
@testable import KoreKani

@Suite("QuizSpeedModeTests")
@MainActor
struct QuizSpeedModeTests {
    // MARK: Continue at once (R18.2, R18.3)

    @Test func plainCorrectAnswerContinuesAtOnce() {
        #expect(QuizSpeedMode.continuesAtOnce(enabled: true, answered: .correct))
    }

    @Test func speedModeOffNeverContinues() {
        #expect(!QuizSpeedMode.continuesAtOnce(enabled: false, answered: .correct))
    }

    @Test func wrongTypoAndRetriesShowTheNormalFeedback() {
        #expect(!QuizSpeedMode.continuesAtOnce(enabled: true, answered: .wrong(diff: nil)))
        #expect(!QuizSpeedMode.continuesAtOnce(enabled: true, answered: .correctWithTypo(matched: "Wasser")))
        #expect(!QuizSpeedMode.continuesAtOnce(enabled: true, answered: .wrongScript))
        #expect(!QuizSpeedMode.continuesAtOnce(enabled: true, answered: .otherItem(hint: "ich")))
    }

    /// "Als richtig werten" never goes through `submit`: the answer that was submitted is the
    /// `.wrong` one, so the later `.correct` keeps the normal feedback and waits for "Weiter".
    @Test func markingWrongAsCorrectDoesNotContinue() {
        #expect(!QuizSpeedMode.continuesAtOnce(enabled: true, answered: .wrong(diff: [0])))
    }

    // MARK: Notice (R18.2)

    @Test func noStageChangeIsPlain() {
        #expect(QuizSpeedNotice(stageChange: nil, showsStage: true) == .plain)
    }

    @Test func movingUpAndDownShowTheNewStage() {
        let up = StageChange(from: 1, to: 2)
        let down = StageChange(from: 6, to: 5)
        #expect(QuizSpeedNotice(stageChange: up, showsStage: true) == .moved(up))
        #expect(QuizSpeedNotice(stageChange: down, showsStage: true) == .moved(down))
    }

    @Test func unchangedStageIsPlain() {
        #expect(QuizSpeedNotice(stageChange: StageChange(from: 1, to: 1), showsStage: true) == .plain)
    }

    @Test func lessonQuizIsAlwaysPlain() {
        #expect(QuizSpeedNotice(stageChange: StageChange(from: 0, to: 1), showsStage: false) == .plain)
    }

    @Test func noticeStaysAboutOneAndAHalfSeconds() {
        #expect(QuizSpeedMode.noticeDuration == .milliseconds(1500))
    }
}
