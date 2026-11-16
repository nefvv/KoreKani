import Testing
import Foundation
@testable import KoreanCore

@Suite struct ItemStateTests {
    private let now = TestSupport.referenceDate

    @Test func defaultsAreLessonReady() {
        let state = ItemState(itemID: "w.x")
        #expect(state.stage == 0)
        #expect(state.isLessonReady)
        #expect(!state.isInReview)
        #expect(!state.isKnown)
        #expect(!state.isHarvested)
        #expect(state.id == "w.x")
        #expect(state.userSynonyms.isEmpty)
        #expect(state.userNote.isEmpty)
    }

    @Test(arguments: 0...9)
    func flagsFollowStage(stage: Int) {
        let state = TestSupport.state("a", stage: stage)
        #expect(state.isLessonReady == (stage == 0))
        #expect(state.isInReview == (1...8).contains(stage))
        #expect(state.isKnown == (stage >= 5))
        #expect(state.isHarvested == (stage == 9))
    }

    @Test(arguments: 1...8)
    func dueWhenNextReviewIsNowOrEarlier(stage: Int) {
        #expect(TestSupport.state("a", stage: stage, nextReviewAt: now).isDue(at: now))
        #expect(TestSupport.state("a", stage: stage, nextReviewAt: now.addingTimeInterval(-1)).isDue(at: now))
        #expect(!TestSupport.state("a", stage: stage, nextReviewAt: now.addingTimeInterval(1)).isDue(at: now))
    }

    @Test func neverDueAtStage0Or9() {
        #expect(!ItemState(itemID: "a", stage: 0, nextReviewAt: now.addingTimeInterval(-100)).isDue(at: now))
        #expect(!ItemState(itemID: "a", stage: 9, nextReviewAt: now.addingTimeInterval(-100)).isDue(at: now))
    }

    @Test func notDueWithoutDate() {
        #expect(!ItemState(itemID: "a", stage: 3, nextReviewAt: nil).isDue(at: now))
    }

    @Test func stageGroupMapsStages() {
        #expect(TestSupport.state("a", stage: 4).stageGroup == .seedling)
        #expect(TestSupport.state("a", stage: 6).stageGroup == .plant)
        #expect(ItemState(itemID: "a", stage: 42).stageGroup == .harvested)
    }
}
