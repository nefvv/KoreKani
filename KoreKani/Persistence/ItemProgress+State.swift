import Foundation
import KoreanCore

/// Conversion between the stored row and KoreanCore's plain value (design §1: the app converts
/// in `ProgressStore`, KoreanCore never sees SwiftData).
extension ItemProgress {
    var state: ItemState {
        ItemState(
            itemID: itemID,
            stage: stage,
            unlockedAt: unlockedAt,
            startedAt: startedAt,
            nextReviewAt: nextReviewAt,
            burnedAt: burnedAt,
            correctResults: correctResults,
            incorrectResults: incorrectResults,
            userSynonyms: userSynonyms,
            userNote: userNote
        )
    }

    /// Copies every learning field of `state` (not `itemID`) and stamps `updatedAt`.
    func apply(_ state: ItemState, at date: Date) {
        stage = state.stage
        unlockedAt = state.unlockedAt
        startedAt = state.startedAt
        nextReviewAt = state.nextReviewAt
        burnedAt = state.burnedAt
        correctResults = state.correctResults
        incorrectResults = state.incorrectResults
        userSynonyms = state.userSynonyms
        userNote = state.userNote
        updatedAt = date
    }
}
