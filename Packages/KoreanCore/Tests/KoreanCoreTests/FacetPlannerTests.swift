import Testing
import Foundation
@testable import KoreanCore

@Suite struct FacetPlannerTests {
    private func plan(_ stage: Int, keyboard: Bool, tiles: Bool) -> [PlannedQuestion] {
        FacetPlanner.plan(stage: stage, koreanKeyboardAvailable: keyboard, preferTiles: tiles)
    }

    private static let flags: [(keyboard: Bool, tiles: Bool)] = [(true, false), (true, true), (false, false), (false, true)]

    @Test(arguments: [1, 2], flags)
    func stagesOneAndTwoAskOnlyMeaningByChoice(stage: Int, flags: (keyboard: Bool, tiles: Bool)) {
        #expect(plan(stage, keyboard: flags.keyboard, tiles: flags.tiles)
            == [PlannedQuestion(facet: .meaning, mode: .multipleChoice)])
    }

    @Test(arguments: flags)
    func stageThreeIsChoiceAndTiles(flags: (keyboard: Bool, tiles: Bool)) {
        #expect(plan(3, keyboard: flags.keyboard, tiles: flags.tiles) == [
            PlannedQuestion(facet: .meaning, mode: .multipleChoice),
            PlannedQuestion(facet: .recall, mode: .syllableTiles),
        ])
    }

    @Test(arguments: flags)
    func stageFourIsGermanTypingAndTiles(flags: (keyboard: Bool, tiles: Bool)) {
        #expect(plan(4, keyboard: flags.keyboard, tiles: flags.tiles) == [
            PlannedQuestion(facet: .meaning, mode: .typingGerman),
            PlannedQuestion(facet: .recall, mode: .syllableTiles),
        ])
    }

    @Test(arguments: 5...8, flags)
    func stagesFiveToEightTypeUnlessTilesAreNeeded(stage: Int, flags: (keyboard: Bool, tiles: Bool)) {
        let recallMode: AnswerMode = flags.keyboard && !flags.tiles ? .typingKorean : .syllableTiles
        #expect(plan(stage, keyboard: flags.keyboard, tiles: flags.tiles) == [
            PlannedQuestion(facet: .meaning, mode: .typingGerman),
            PlannedQuestion(facet: .recall, mode: recallMode),
        ])
    }

    @Test(arguments: [-1, 0, 9, 10, 100], flags)
    func stagesWithoutReviewsAreEmpty(stage: Int, flags: (keyboard: Bool, tiles: Bool)) {
        #expect(plan(stage, keyboard: flags.keyboard, tiles: flags.tiles).isEmpty)
    }

    @Test(arguments: 1...8, flags)
    func meaningComesFirstAndStagesOneAndTwoNeverAskRecall(stage: Int, flags: (keyboard: Bool, tiles: Bool)) {
        let result = plan(stage, keyboard: flags.keyboard, tiles: flags.tiles)
        #expect(result.first?.facet == .meaning)
        if stage <= 2 {
            #expect(!result.contains { $0.facet == .recall })
        }
    }

    @Test(arguments: 1...8, flags)
    func preferTypingTypesEveryRecallFromStageThree(stage: Int, flags: (keyboard: Bool, tiles: Bool)) {
        let result = FacetPlanner.plan(stage: stage, koreanKeyboardAvailable: flags.keyboard, preferTiles: flags.tiles, preferTyping: true)
        let recall = result.first { $0.facet == .recall }?.mode
        if stage <= 2 {
            #expect(recall == nil)
        } else {
            #expect(recall == (flags.keyboard && !flags.tiles ? .typingKorean : .syllableTiles))
        }
        // Meaning is not affected.
        #expect(result.first == plan(stage, keyboard: flags.keyboard, tiles: flags.tiles).first)
    }

    @Test func lessonQuizIsMeaningByChoice() {
        #expect(FacetPlanner.lessonQuiz() == PlannedQuestion(facet: .meaning, mode: .multipleChoice))
    }

    /// "Immer schreiben" (R10.6): no multiple choice at any stage; the facets stay the same.
    @Test(arguments: 1...8)
    func typeMeaningTypesFromTheFirstStage(stage: Int) {
        let typed = FacetPlanner.plan(stage: stage, koreanKeyboardAvailable: true, preferTiles: false, preferTyping: true, typeMeaning: true)
        let usual = FacetPlanner.plan(stage: stage, koreanKeyboardAvailable: true, preferTiles: false)
        #expect(typed.allSatisfy { $0.mode.isTyping })
        #expect(typed.map(\.facet) == usual.map(\.facet))
        // Without a Korean keyboard only Recall falls back to tiles.
        let noKeyboard = FacetPlanner.plan(stage: stage, koreanKeyboardAvailable: false, preferTiles: false, preferTyping: true, typeMeaning: true)
        #expect(noKeyboard.allSatisfy { $0.mode == ($0.facet == .meaning ? .typingGerman : .syllableTiles) })
        #expect(FacetPlanner.lessonQuiz(typed: true).mode == .typingGerman)
    }
}
