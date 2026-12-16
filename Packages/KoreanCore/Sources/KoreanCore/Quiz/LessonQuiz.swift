import Foundation

/// What `LessonQuiz.submit` reports back.
public struct LessonSubmission: Sendable, Equatable {
    /// `.correct` or `.wrong(diff: nil)`.
    public let outcome: AnswerOutcome
    /// Set when this answer passed the item. The app moves it to stage 1 right away (R4.6).
    public let passedItemID: String?

    public init(outcome: AnswerOutcome, passedItemID: String? = nil) {
        self.outcome = outcome
        self.passedItemID = passedItemID
    }
}

/// The quiz at the end of a lesson (R4.5–R4.8, design §6): every item once as a Meaning
/// question in multiple-choice mode, in lesson order. A wrong answer puts the question back at
/// the end of the queue. Wrong answers are not counted anywhere.
public struct LessonQuiz: Sendable {
    private let items: [ContentItem]
    private let context: QuizContext
    private let lessonBatch: Set<String>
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
    public init<R: RandomNumberGenerator & Sendable>(items: [ContentItem], context: QuizContext, rng: R) {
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

    /// Judges the answer to `current` (a `.choice`) → `feedback`.
    /// Returns `nil` (and changes nothing) when the phase is not `asking`.
    @discardableResult
    public mutating func submit(_ answer: Answer) -> LessonSubmission? {
        guard phase == .asking, let question = current, !queue.isEmpty else { return nil }

        let isCorrect = answer == .choice(itemID: question.itemID)
        let outcome: AnswerOutcome = isCorrect ? .correct : .wrong(diff: nil)
        phase = .feedback
        lastOutcome = outcome

        let index = queue.removeFirst()
        guard isCorrect else {
            queue.append(index)
            return LessonSubmission(outcome: outcome)
        }
        passedItemIDs.append(question.itemID)
        return LessonSubmission(outcome: outcome, passedItemID: question.itemID)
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
        let planned = FacetPlanner.lessonQuiz
        let options = DistractorPicker.options(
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
