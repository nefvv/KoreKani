import Foundation
import KoreanCore

/// Session state of the lesson flow (R4): first the cards, then the quiz. Wrapped in `@State` by
/// `LessonFlowView`; kept free of SwiftUI so it can be unit-tested.
@Observable
@MainActor
final class LessonFlowModel {
    enum Phase: Equatable {
        /// Nothing lesson-ready (Home only offers lessons when there are some, so this is a
        /// race at most): the flow shows a short note and a close button.
        case empty
        case cards
        case quiz
        /// Every item passed (or the learner left): the flow closes.
        case finished
    }

    private let model: AppModel
    /// How well the learner already knows a new word (R4.9).
    enum Familiarity: Equatable {
        /// "Kenne ich etwas": starts at "Pflanze I".
        case some
        /// "Kenne ich gut": harvested at once.
        case good
    }

    /// The last word marked as known. It is saved with the learner's next step, so until then "Rückgängig"
    /// simply puts the card back.
    struct Marked: Equatable {
        let item: ContentItem
        let familiarity: Familiarity
        fileprivate let index: Int
        fileprivate let replacementID: String?
    }

    /// The batch, taken once at start (R4.1, R4.2). A word marked as known leaves it, and the next new word
    /// joins at the end (R4.9).
    private(set) var items: [ContentItem]
    private(set) var marked: Marked?
    private(set) var cardIndex = 0
    private(set) var phase: Phase
    private(set) var quiz: LessonQuiz?
    /// Every item was passed (not left with the "X"): the lesson ends with its own sound.
    private(set) var isCompleted = false
    /// The question (and its feedback) on screen when the quiz finished or was left, so the
    /// correct banner stays visible while the cover slides away instead of a blank screen.
    private(set) var closingQuestion: Question?
    private(set) var closingOutcome: AnswerOutcome?
    /// 0 → 1 for the item the last answer passed; cleared on `advance()`. Kept while closing.
    private(set) var stageChange: StageChange?

    init(model: AppModel) {
        self.model = model
        let batch = model.lessonBatch()
        items = batch
        phase = batch.isEmpty ? .empty : .cards
    }

    // MARK: Cards

    var currentCard: ContentItem? { phase == .cards ? items[cardIndex] : nil }
    var isFirstCard: Bool { cardIndex == 0 }
    var isLastCard: Bool { cardIndex == items.count - 1 }

    /// The next card; on the last card it starts the quiz (R4.5).
    func nextCard() {
        guard phase == .cards else { return }
        saveMarked()
        if isLastCard {
            quiz = model.makeLessonQuiz(items: items)
            phase = quiz?.phase == .finished ? .finished : .quiz
        } else {
            cardIndex += 1
        }
    }

    func previousCard() {
        guard phase == .cards, cardIndex > 0 else { return }
        saveMarked()
        cardIndex -= 1
    }

    /// "Kenne ich etwas" / "Kenne ich gut" (R4.9): the card leaves the lesson and is not asked in its quiz.
    func mark(_ familiarity: Familiarity) {
        guard let item = currentCard else { return }
        saveMarked()
        let replacement = model.nextLessonItem(excluding: Set(items.map(\.id)))
        marked = Marked(item: item, familiarity: familiarity, index: cardIndex, replacementID: replacement?.id)
        items.remove(at: cardIndex)
        if let replacement { items.append(replacement) }
        if items.isEmpty {
            // The very last new word: nothing is left to show or to ask.
            saveMarked()
            isCompleted = true
            phase = .finished
        } else {
            cardIndex = min(cardIndex, items.count - 1)
        }
    }

    /// "Rückgängig": the card is back where it was.
    func undoMark() {
        guard phase == .cards, let marked else { return }
        if let id = marked.replacementID { items.removeAll { $0.id == id } }
        items.insert(marked.item, at: marked.index)
        cardIndex = marked.index
        self.marked = nil
    }

    private func saveMarked() {
        guard let marked else { return }
        self.marked = nil
        switch marked.familiarity {
        case .some: model.markFamiliar(itemID: marked.item.id)
        case .good: model.markKnown(itemID: marked.item.id)
        }
    }

    // MARK: Quiz

    var question: Question? { quiz?.current }
    var outcome: AnswerOutcome? { quiz?.lastOutcome }

    /// What the flow shows: the current question, or the last one while the flow closes.
    var shownQuestion: Question? { question ?? closingQuestion }
    var shownOutcome: AnswerOutcome? { question == nil ? closingOutcome : outcome }

    /// 0…1 for the progress bar: the first half is the cards, the second half the passed items.
    var progress: Double {
        switch phase {
        case .empty: 0
        case .cards: Double(cardIndex) / Double(items.count) / 2
        case .quiz: 0.5 + (quiz?.progress ?? 0) / 2
        case .finished: 1
        }
    }

    /// Judges the answer, saves a passed item right away (R4.6, R4.7) and returns the outcome.
    /// Wrong answers only requeue the question (R4.8).
    func submit(_ answer: Answer) -> AnswerOutcome? {
        guard var current = quiz, let submission = current.submit(answer) else { return nil }
        quiz = current
        record(submission)
        return submission.outcome
    }

    /// "Nochmal tippen" (R5.11), only after a wrong typed answer ("Immer schreiben").
    var canRetype: Bool { quiz?.canRetypeLast == true && model.allowCorrection }

    func retype() {
        guard canRetype else { return }
        quiz?.retypeLast()
    }

    /// "Synonym hinzufügen" for the current word (R7.9), as in a review.
    /// - Returns: false when `text` adds nothing.
    func addSynonym(_ text: String) -> Bool {
        guard phase == .quiz, var current = quiz, let id = question?.itemID,
              let synonym = model.addSynonym(itemID: id, text) else { return false }
        let submission = current.addSynonym(synonym, acceptsLast: model.allowCorrection)
        quiz = current
        if let submission { record(submission) }
        return true
    }

    private func record(_ submission: LessonSubmission) {
        guard let id = submission.passedItemID else { return }
        model.passLesson(itemID: id)
        stageChange = StageChange(from: 0, to: 1)
    }

    func advance() {
        guard phase == .quiz, var current = quiz else { return }
        let change = stageChange
        stageChange = nil
        let shown = (current.current, current.lastOutcome)
        current.advance()
        quiz = current
        if current.phase == .finished {
            stageChange = change
            isCompleted = true
            finish(showing: shown)
        }
    }

    /// The "X" (R4.7): passed items are already saved, the rest stay lesson-ready.
    func end() {
        guard phase == .cards || phase == .quiz else { return }
        saveMarked()
        let shown = (quiz?.current, quiz?.lastOutcome)
        quiz?.end()
        finish(showing: shown)
    }

    private func finish(showing shown: (Question?, AnswerOutcome?)) {
        closingQuestion = shown.0
        closingOutcome = shown.1
        phase = .finished
    }
}
