import KoreanCore
import Observation

/// Local state of one review session (R5): wraps the `ReviewSession`, saves every determined
/// result right away and decides what the flow shows. Kept apart from the view to be testable.
///
/// In practice mode (R15.3) nothing is saved and no stage change is shown.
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
    /// Practice (R15): results are neither saved nor shown as stage changes.
    let isPractice: Bool

    /// - Parameters:
    ///   - allowCorrection: reads the "Antwort korrigieren erlauben" setting when asked.
    ///   - save: persists one determined result (`AppModel.save(_:)`). Never called in practice.
    ///   - isPractice: a practice session (R15.3).
    init(session: ReviewSession, allowCorrection: @escaping () -> Bool, save: @escaping (ItemResult) -> Void, isPractice: Bool = false) {
        self.session = session
        self.allowCorrection = allowCorrection
        self.save = save
        self.isPractice = isPractice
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
        record(submission.completed)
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
        record(submission.completed)
    }

    /// The "X" (R5.9): determined results are already saved, partly answered items stay due.
    func end() {
        session.end()
        updateScreen()
    }

    private func record(_ completed: ItemResult?) {
        guard !isPractice else { return }
        if let completed { save(completed) }
        stageChange = completed.map(StageChange.init)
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
