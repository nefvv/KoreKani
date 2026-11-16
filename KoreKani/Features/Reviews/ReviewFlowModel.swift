import KoreanCore
import Observation

/// Local state of one review session (R5): wraps the `ReviewSession`, saves every determined
/// result right away and decides what the flow shows. Kept apart from the view to be testable.
@Observable @MainActor
final class ReviewFlowModel {
    enum Screen: Equatable {
        case asking
        case summary
        /// Nothing was determined (R5.9 / design §8): just close, no summary.
        case closed
    }

    private(set) var session: ReviewSession
    private(set) var screen: Screen = .asking
    /// The stage move of the item the last answer completed; cleared on `advance()`.
    private(set) var stageChange: StageChange?
    private let allowCorrection: () -> Bool
    private let save: (ItemResult) -> Void

    /// - Parameters:
    ///   - allowCorrection: reads the "Antwort korrigieren erlauben" setting when asked.
    ///   - save: persists one determined result (`AppModel.save(_:)`).
    init(session: ReviewSession, allowCorrection: @escaping () -> Bool, save: @escaping (ItemResult) -> Void) {
        self.session = session
        self.allowCorrection = allowCorrection
        self.save = save
        updateScreen()
    }

    var question: Question? { session.current }
    var outcome: AnswerOutcome? { session.lastOutcome }
    var progress: Double { session.progress }
    var results: [ItemResult] { session.results }
    var canCorrect: Bool { session.canCorrectLast && allowCorrection() }

    /// Judges an answer; a completed item is saved before this returns. Nil when refused.
    func submit(_ answer: Answer) -> AnswerOutcome? {
        guard let submission = session.submit(answer) else { return nil }
        if let completed = submission.completed { save(completed) }
        stageChange = submission.completed.map(StageChange.init)
        return submission.outcome
    }

    func advance() {
        stageChange = nil
        session.advance()
        updateScreen()
    }

    /// "Als richtig werten" (R5.11), only when `canCorrect`.
    func correct() {
        guard canCorrect, let submission = session.correctLast() else { return }
        if let completed = submission.completed { save(completed) }
        stageChange = submission.completed.map(StageChange.init)
    }

    /// The "X" (R5.9): determined results are already saved, partly answered items stay due.
    func end() {
        session.end()
        updateScreen()
    }

    private func updateScreen() {
        guard session.phase == .finished else { return }
        screen = session.results.isEmpty ? .closed : .summary
    }
}

/// The summary numbers and lists of R5.10.
struct ReviewSummary: Equatable {
    let correct: Int
    let wrong: Int
    let promoted: [ItemResult]
    let demoted: [ItemResult]

    init(results: [ItemResult]) {
        correct = results.filter(\.isCorrect).count
        wrong = results.count - correct
        promoted = results.filter { $0.stageAfter > $0.stageBefore }
        demoted = results.filter { $0.stageAfter < $0.stageBefore }
    }
}
