import Testing
import Foundation
@testable import KoreanCore

@Suite struct SRSEngineTests {
    private let now = TestSupport.referenceDate
    private let hour = TestSupport.hour

    private func date(_ hours: Int, _ minutes: Int = 0, _ seconds: Int = 0) -> Date {
        now.addingTimeInterval(Double(hours) * 3600 + Double(minutes * 60 + seconds))
    }

    // MARK: floorToHour

    @Test func floorKeepsFullHour() {
        #expect(SRSEngine.floorToHour(now) == now)
    }

    @Test func floorRoundsDown() {
        #expect(SRSEngine.floorToHour(date(0, 59, 59)) == now)
        #expect(SRSEngine.floorToHour(date(0, 0, 1)) == now)
        #expect(SRSEngine.floorToHour(date(0, 0, -1)) == date(-1))
    }

    @Test func floorRoundsTowardsThePastBefore1970() {
        let date = Date(timeIntervalSince1970: -1)
        #expect(SRSEngine.floorToHour(date) == Date(timeIntervalSince1970: -3600))
        #expect(SRSEngine.floorToHour(Date(timeIntervalSince1970: -3600)) == Date(timeIntervalSince1970: -3600))
        #expect(SRSEngine.floorToHour(Date(timeIntervalSince1970: -3601)) == Date(timeIntervalSince1970: -7200))
    }

    @Test func floorDropsFractionalSeconds() {
        #expect(SRSEngine.floorToHour(now.addingTimeInterval(0.75)) == now)
    }

    // MARK: intervals

    @Test(arguments: [(1, 4), (2, 8), (3, 23), (4, 47), (5, 167), (6, 335), (7, 719), (8, 2879)])
    func intervalPerStage(stage: Int, hours: Int) {
        #expect(SRSEngine.interval(forStage: stage) == Double(hours) * 3600)
    }

    @Test(arguments: [0, 9, -1, 10])
    func noIntervalWithoutReviews(stage: Int) {
        #expect(SRSEngine.interval(forStage: stage) == nil)
        #expect(SRSEngine.nextReviewDate(forStage: stage, answeredAt: now) == nil)
    }

    @Test(arguments: [(1, 4), (2, 8), (3, 23), (4, 47), (5, 167), (6, 335), (7, 719), (8, 2879)])
    func nextReviewDateAddsIntervalToFullHour(stage: Int, hours: Int) {
        let answered = date(0, 37, 12)
        #expect(SRSEngine.nextReviewDate(forStage: stage, answeredAt: answered) == date(hours))
    }

    @Test func hourRounding() {
        let answered = date(0, 59, 59)
        let outcome = SRSEngine.apply(stage: 1, incorrectAnswers: 0, answeredAt: answered)
        #expect(outcome.newStage == 2)
        #expect(outcome.nextReviewAt == date(8))
        // The lesson case: stage 0 -> 1 answered 10:59:59 gives 14:00:00.
        #expect(SRSEngine.nextReviewDate(forStage: 1, answeredAt: answered) == date(4))
    }

    // MARK: newStage

    @Test(arguments: [
        (1, 0, 2), (8, 0, 9), (1, 1, 1), (3, 1, 2), (4, 3, 2), (5, 1, 3), (6, 2, 4), (8, 4, 4), (5, 5, 1),
    ])
    func requiredTable(stage: Int, wrong: Int, expected: Int) {
        #expect(SRSEngine.newStage(stage: stage, incorrectAnswers: wrong) == expected)
    }

    @Test(arguments: 1...8)
    func noWrongAnswerAdvancesOne(stage: Int) {
        #expect(SRSEngine.newStage(stage: stage, incorrectAnswers: 0) == stage + 1)
    }

    @Test(arguments: 1...8)
    func manyWrongAnswersNeverGoBelowOne(stage: Int) {
        #expect(SRSEngine.newStage(stage: stage, incorrectAnswers: 100) == 1)
    }

    @Test func stepsRoundUp() {
        #expect(SRSEngine.newStage(stage: 4, incorrectAnswers: 2) == 3)
        #expect(SRSEngine.newStage(stage: 4, incorrectAnswers: 3) == 2)
        #expect(SRSEngine.newStage(stage: 7, incorrectAnswers: 1) == 5)
        #expect(SRSEngine.newStage(stage: 7, incorrectAnswers: 2) == 5)
        #expect(SRSEngine.newStage(stage: 7, incorrectAnswers: 3) == 3)
    }

    // MARK: apply

    @Test func applyAdvancesAndSchedules() {
        let outcome = SRSEngine.apply(stage: 3, incorrectAnswers: 0, answeredAt: date(0, 20))
        #expect(outcome == .init(newStage: 4, nextReviewAt: date(47), burnedAt: nil))
    }

    @Test func applyWithWrongAnswerSchedulesNewStage() {
        let outcome = SRSEngine.apply(stage: 6, incorrectAnswers: 1, answeredAt: date(0, 20))
        #expect(outcome == .init(newStage: 4, nextReviewAt: date(47), burnedAt: nil))
    }

    @Test func applyBurnsAtStage9() {
        let answered = date(0, 20)
        let outcome = SRSEngine.apply(stage: 8, incorrectAnswers: 0, answeredAt: answered)
        #expect(outcome == .init(newStage: 9, nextReviewAt: nil, burnedAt: answered))
    }

    // MARK: applyReview

    @Test func applyReviewCorrectResult() {
        var state = TestSupport.state("a", stage: 2)
        state.correctResults = 3
        state.incorrectResults = 1
        state.userNote = "note"
        let result = SRSEngine.applyReview(to: state, incorrectAnswers: 0, at: date(0, 5))
        #expect(result.stage == 3)
        #expect(result.nextReviewAt == date(23))
        #expect(result.burnedAt == nil)
        #expect(result.correctResults == 4)
        #expect(result.incorrectResults == 1)
        #expect(result.userNote == "note")
        #expect(result.unlockedAt == state.unlockedAt)
        #expect(result.startedAt == state.startedAt)
    }

    @Test func applyReviewIncorrectResultCountsOnce() {
        let state = TestSupport.state("a", stage: 7)
        let result = SRSEngine.applyReview(to: state, incorrectAnswers: 3, at: now)
        #expect(result.stage == 3)
        #expect(result.correctResults == 0)
        #expect(result.incorrectResults == 1)
        #expect(result.nextReviewAt == date(23))
    }

    @Test func applyReviewBurns() {
        let state = TestSupport.state("a", stage: 8)
        let result = SRSEngine.applyReview(to: state, incorrectAnswers: 0, at: date(0, 10))
        #expect(result.stage == 9)
        #expect(result.nextReviewAt == nil)
        #expect(result.burnedAt == date(0, 10))
        #expect(result.correctResults == 1)
    }

    @Test func applyReviewClearsOldBurnDateWhenNotBurned() {
        var state = TestSupport.state("a", stage: 3)
        state.burnedAt = now
        #expect(SRSEngine.applyReview(to: state, incorrectAnswers: 0, at: now).burnedAt == nil)
    }

    @Test(arguments: [0, 9])
    func applyReviewIgnoresStatesNotInReview(stage: Int) {
        let state = TestSupport.state("a", stage: stage)
        #expect(SRSEngine.applyReview(to: state, incorrectAnswers: 0, at: now) == state)
        #expect(SRSEngine.applyReview(to: state, incorrectAnswers: 2, at: now) == state)
    }

    // MARK: passLesson

    @Test func passLessonStartsReviews() {
        var state = TestSupport.state("a", stage: 0)
        state.correctResults = 2
        state.incorrectResults = 1
        let at = date(0, 59, 59)
        let result = SRSEngine.passLesson(state, at: at)
        #expect(result.stage == 1)
        #expect(result.startedAt == at)
        #expect(result.nextReviewAt == date(4))
        #expect(result.correctResults == 2)
        #expect(result.incorrectResults == 1)
        #expect(result.burnedAt == nil)
    }

    @Test(arguments: 1...9)
    func passLessonIgnoresOtherStages(stage: Int) {
        let state = TestSupport.state("a", stage: stage)
        #expect(SRSEngine.passLesson(state, at: now) == state)
    }

    // MARK: relearn

    @Test func relearnHarvestedItem() throws {
        var state = TestSupport.state("a", stage: 9)
        state.correctResults = 7
        state.incorrectResults = 2
        state.userSynonyms = ["x"]
        state.userNote = "keep"
        let result = try #require(SRSEngine.relearn(state, at: date(0, 30)))
        #expect(result.stage == 1)
        #expect(result.nextReviewAt == date(4))
        #expect(result.burnedAt == nil)
        #expect(result.correctResults == 7)
        #expect(result.incorrectResults == 2)
        #expect(result.userSynonyms == ["x"])
        #expect(result.userNote == "keep")
        #expect(result.startedAt == state.startedAt)
    }

    @Test(arguments: 0...8)
    func relearnOnlyAtStage9(stage: Int) {
        #expect(SRSEngine.relearn(TestSupport.state("a", stage: stage), at: now) == nil)
    }
}
