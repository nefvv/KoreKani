import Foundation

/// The one primary action of the Home screen (R2.1), in this order of precedence.
enum HomeAction: Equatable, Sendable {
    /// Reviews are due: "Wiederholen" with the count.
    case reviews(count: Int)
    /// Nothing due, but lesson-ready items exist: "Neue Wörter lernen" with the count.
    case lessons(count: Int)
    /// Nothing to do now: "Alles erledigt" with the time of the next review.
    case waiting(nextReview: Date)
    /// No lessons and no review scheduled any more: "Alles gelernt".
    case allLearned
}
