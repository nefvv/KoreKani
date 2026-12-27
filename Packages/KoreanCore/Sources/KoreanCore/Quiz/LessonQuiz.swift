import Foundation

/// What `LessonQuiz.submit` reports back.
public struct LessonSubmission: Sendable, Equatable {
    /// `.correct` or `.wrong(diff: nil)`; typed answers also `.correctWithTypo` and the retry `.wrongScript`.
    public let outcome: AnswerOutcome
    /// Set when this answer passed the item. The app moves it to stage 1 right away (R4.6).
    public let passedItemID: String?

    public init(outcome: AnswerOutcome, passedItemID: String? = nil) {
        self.outcome = outcome
        self.passedItemID = passedItemID
    }
}

/// The quiz at the end of a lesson (R4.5–R4.8, design §6): every item once as a Meaning
/// question in lesson order, multiple choice or typed ("Immer schreiben", R10.6). A wrong answer puts the question back at
/// the end of the queue. Wrong answers are not counted anywhere.
public struct LessonQuiz: Sendable {
    private let items: [ContentItem]
    private let context: QuizContext
    private let lessonBatch: Set<String>
    private let isTyped: Bool
    private let userSynonyms: [String: [String]]
    private var rng: AnyRandomGenerator
    /// Indices into `items` still to be passed; the first one is on screen.
    private var queue: [Int]
    private var presentedCount = 0

    public private(set) var phase: QuizPhase = .finished
    /// The question on screen, during `asking` and `feedback`. `nil` when finished.
    public private(set) var current: Question?
    /// The outcome shown during `feedback`; `nil` in the other phases.
    public private(set) var lastOutcome: AnswerOutcome?
    /// IDs of the items answered correctly so far, in that order.
    public private(set) var passedItemIDs: [String] = []

    /// - Parameters:
    ///   - items: the lesson batch, in lesson order.
    ///   - context: unlocked items and their stages, for the distractors. The batch itself
    ///     counts as "part of the current lesson batch" (design §5).
    ///   - typed: the learner types the meaning instead of choosing it.
    ///   - userSynonyms: own synonyms by item id, accepted for typed answers.
    public init<R: RandomNumberGenerator & Sendable>(
        items: [ContentItem],
        context: QuizContext,
        rng: R,
        typed: Bool = false,
        userSynonyms: [String: [String]] = [:]
    ) {
        isTyped = typed
        self.userSynonyms = userSynonyms
        self.items = items
        self.context = context
        self.rng = AnyRandomGenerator(rng)
        lessonBatch = Set(items.map(\.id))
        queue = Array(items.indices)
        presentNextOrFinish()
    }

    /// Number of items in the quiz.
    public var totalItems: Int {
        items.count
    }

    /// Passed items divided by all items, 0…1. 1 for an empty quiz.
    public var progress: Double {
        items.isEmpty ? 1 : Double(passedItemIDs.count) / Double(items.count)
    }

    /// True right after a wrong typed answer, until `correctLast()` was used (R5.11).
    public var canCorrectLast: Bool {
        phase == .feedback && isTyped && lastOutcome == .wrong(diff: nil)
    }

    /// Judges the answer to `current` (`.choice`, or `.text` when typed) → `feedback`. A typed answer
    /// in Hangul is a retry (`.wrongScript`, R6.5): the phase stays `asking`.
    /// Returns `nil` (and changes nothing) when the phase is not `asking`.
    @discardableResult
    public mutating func submit(_ answer: Answer) -> LessonSubmission? {
        guard phase == .asking, let question = current, !queue.isEmpty else { return nil }

        let outcome = judge(answer, to: question)
        guard !outcome.isRetry else { return LessonSubmission(outcome: outcome) }
        phase = .feedback
        lastOutcome = outcome

        let index = queue.removeFirst()
        guard outcome.isCorrect else {
            queue.append(index)
            return LessonSubmission(outcome: outcome)
        }
        passedItemIDs.append(question.itemID)
        return LessonSubmission(outcome: outcome, passedItemID: question.itemID)
    }

    /// "Als richtig werten" (R5.11): the wrong typed answer just given counts as correct, so the item
    /// is passed and not asked again. Returns `nil` (and changes nothing) unless `canCorrectLast`.
    @discardableResult
    public mutating func correctLast() -> LessonSubmission? {
        guard canCorrectLast, let question = current else { return nil }
        // `submit` just put it at the end of the queue.
        queue.removeLast()
        lastOutcome = .correct
        passedItemIDs.append(question.itemID)
        return LessonSubmission(outcome: .correct, passedItemID: question.itemID)
    }

    private func judge(_ answer: Answer, to question: Question) -> AnswerOutcome {
        guard isTyped, case .text(let text) = answer else {
            return answer == .choice(itemID: question.itemID) ? .correct : .wrong(diff: nil)
        }
        let synonyms = userSynonyms[question.itemID] ?? []
        switch GermanAnswerChecker.check(text, item: question.item, locale: context.locale, userSynonyms: synonyms) {
        case .correct: return .correct
        case .correctWithTypo(let matched): return .correctWithTypo(matched: matched)
        case .wrong: return .wrong(diff: nil)
        case .wrongScript: return .wrongScript
        }
    }

    /// Leaves `feedback`: shows the next question, or finishes when all items are passed.
    public mutating func advance() {
        guard phase == .feedback else { return }
        presentNextOrFinish()
    }

    /// The learner leaves early (R4.7): passed items keep their result, the rest is dropped.
    public mutating func end() {
        phase = .finished
        current = nil
        lastOutcome = nil
    }

    private mutating func presentNextOrFinish() {
        guard let index = queue.first else {
            end()
            return
        }
        let item = items[index]
        let planned = FacetPlanner.lessonQuiz(typed: isTyped)
        let options = isTyped ? [] : DistractorPicker.options(
            for: item,
            unlockedItems: context.unlockedItems,
            stages: context.stages,
            lessonBatch: lessonBatch,
            locale: context.locale,
            meaningKeys: context.meaningKeys,
            using: &rng
        )
        presentedCount += 1
        current = Question(id: presentedCount, item: item, facet: planned.facet, mode: planned.mode, prompt: item.korean, options: options)
        phase = .asking
        lastOutcome = nil
    }
}
