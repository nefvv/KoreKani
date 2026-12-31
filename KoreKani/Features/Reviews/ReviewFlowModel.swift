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
    private let storeSynonym: (_ itemID: String, _ text: String) -> String?
    /// Called once when a practice session reaches its summary (it counts for the streak, R23.1).
    private let practiceFinished: () -> Void
    /// Practice (R15): results are neither saved nor shown as stage changes.
    let isPractice: Bool

    /// - Parameters:
    ///   - allowCorrection: reads the "Nochmal tippen erlauben" setting when asked.
    ///   - save: persists one determined result (`AppModel.save(_:)`). Never called in practice.
    ///   - storeSynonym: `AppModel.addSynonym(itemID:_:)`; also used in practice (R7.9).
    ///   - isPractice: a practice session (R15.3).
    ///   - practiceFinished: `AppModel.recordPracticeFinished()`; never called for a review.
    init(session: ReviewSession, allowCorrection: @escaping () -> Bool, save: @escaping (ItemResult) -> Void, storeSynonym: @escaping (_ itemID: String, _ text: String) -> String? = { _, _ in nil }, isPractice: Bool = false, practiceFinished: @escaping () -> Void = {}) {
        self.session = session
        self.allowCorrection = allowCorrection
        self.save = save
        self.storeSynonym = storeSynonym
        self.isPractice = isPractice
        self.practiceFinished = practiceFinished
        updateScreen()
    }

    var question: Question? { session.current }
    var outcome: AnswerOutcome? { session.lastOutcome }
    var progress: Double { session.progress }
    var results: [ItemResult] { session.results }
    var canRetype: Bool { session.canRetypeLast && allowCorrection() }

    /// "Letzte 10" (R5.12) is offered while words are left that were not shown yet. Using it
    /// leaves none, so it cannot be offered twice.
    var canWrapUp: Bool { screen == .asking && session.waitingItems > 0 }

    /// Limits the session to the words already begun; the rest stay due.
    func wrapUp() {
        guard canWrapUp else { return }
        session.wrapUp()
    }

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

    /// "Nochmal tippen" (R5.11), only when `canRetype`.
    func retype() {
        guard canRetype else { return }
        session.retypeLast()
    }

    /// "Synonym hinzufügen" for the current word (R7.9). A wrong typed answer that is right with it
    /// counts as correct, unless the setting forbids taking answers back.
    /// - Returns: false when `text` adds nothing.
    func addSynonym(_ text: String) -> Bool {
        guard let id = question?.itemID, let synonym = storeSynonym(id, text) else { return false }
        if let submission = session.addSynonym(synonym, acceptsLast: allowCorrection()) { record(submission.completed) }
        return true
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
        guard session.phase == .finished, screen == .asking else { return }
        screen = session.results.isEmpty ? .closed : .summary
        if isPractice, screen == .summary { practiceFinished() }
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
