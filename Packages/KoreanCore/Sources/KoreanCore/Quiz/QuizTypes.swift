import Foundation

/// What a quiz needs to know about the learner's unlocked content.
public struct QuizContext: Sendable {
    /// The locale meanings are read in (`Content.locale`).
    public let locale: String
    /// All items of unlocked levels that exist in the content. Items of locked levels never
    /// appear in questions, distractors or tiles (R3.6).
    public let unlockedItems: [ContentItem]
    /// Current stage per item ID for `unlockedItems`. A missing ID counts as stage 0.
    public let stages: [String: Int]
    /// Meaning keys (design §7.1) of every unlocked item, computed once per session: with
    /// thousands of words, computing them per question made multiple choice slow.
    public let meaningKeys: [String: Set<String>]

    public init(locale: String, unlockedItems: [ContentItem], stages: [String: Int]) {
        self.locale = locale
        self.unlockedItems = unlockedItems
        self.stages = stages
        meaningKeys = Dictionary(
            unlockedItems.map { ($0.id, GermanNormalizer.meaningKeys($0, locale: locale)) },
            uniquingKeysWith: { first, _ in first }
        )
    }
}

/// One due item going into a review session.
public struct ReviewEntry: Sendable, Equatable {
    public let item: ContentItem
    /// The state at session start: its stage is the result's `stageBefore`, its user synonyms
    /// are accepted for Meaning answers (R7.4).
    public private(set) var state: ItemState
    /// The facets to ask and their modes, from `FacetPlanner`.
    public let plan: [PlannedQuestion]

    public init(item: ContentItem, state: ItemState, plan: [PlannedQuestion]) {
        self.item = item
        self.state = state
        self.plan = plan
    }

    mutating func addSynonym(_ synonym: String) {
        state.userSynonyms.append(synonym)
    }
}

/// A question as shown on screen.
public struct Question: Sendable, Equatable, Identifiable {
    /// Unique per presentation: a question that is asked again after a wrong answer gets a new
    /// id (and new options or tiles). A retry after a wrong-script answer keeps it.
    public let id: Int
    public let item: ContentItem
    public let facet: Facet
    public let mode: AnswerMode
    /// Meaning: the Korean word. Recall: `recallHint ?? primary` (design §5).
    public let prompt: String
    /// Filled for `.multipleChoice`, otherwise empty.
    public let options: [ChoiceOption]
    /// Filled for `.syllableTiles`, otherwise empty.
    public let tiles: [Tile]
    /// A listening question (R25): the app speaks `prompt` instead of showing it. Judged like any
    /// other Meaning question.
    public let isListening: Bool

    /// Recall only: the example sentence with a gap for the word, shown with the prompt (R28).
    public let cloze: ClozeSentence?

    public var itemID: String { item.id }

    public init(id: Int, item: ContentItem, facet: Facet, mode: AnswerMode, prompt: String, options: [ChoiceOption] = [], tiles: [Tile] = [], isListening: Bool = false, cloze: ClozeSentence? = nil) {
        self.id = id
        self.item = item
        self.facet = facet
        self.mode = mode
        self.prompt = prompt
        self.options = options
        self.tiles = tiles
        self.isListening = isListening
        self.cloze = cloze
    }
}

/// What the learner hands in.
public enum Answer: Sendable, Equatable {
    /// Multiple choice: the `itemID` of the chosen option.
    case choice(itemID: String)
    /// A typed answer, or the syllables of the placed tiles joined together.
    case text(String)
}

/// How an answer was judged.
public enum AnswerOutcome: Sendable, Equatable {
    case correct
    /// Correct through typo tolerance; show "Kleiner Tippfehler – richtig: <matched>" (R6.2).
    case correctWithTypo(matched: String)
    /// Counted as wrong. For a Recall answer with as many syllables as the correct one, `diff`
    /// holds the differing positions (R6.7, `KoreanAnswerChecker.markDifferences`).
    case wrong(diff: [Int]?)
    /// Wrong script (R6.5): not counted, the same question is asked again right away.
    case wrongScript
    /// Another unlocked item with a shared meaning (R6.6): not counted, asked again right away.
    case otherItem(hint: String)

    /// `.correct` or `.correctWithTypo`.
    public var isCorrect: Bool {
        switch self {
        case .correct, .correctWithTypo: true
        case .wrong, .wrongScript, .otherItem: false
        }
    }

    /// `.wrongScript` or `.otherItem`: the learner tries again without a penalty.
    public var isRetry: Bool {
        switch self {
        case .wrongScript, .otherItem: true
        case .correct, .correctWithTypo, .wrong: false
        }
    }
}

/// The determined result of one item in a review session (R5.8).
public struct ItemResult: Sendable, Equatable, Identifiable {
    public let itemID: String
    public let stageBefore: Int
    /// Wrong answers across all facets of the item, without answers taken back by "Nochmal tippen".
    public let incorrectAnswers: Int

    public var id: String { itemID }

    public init(itemID: String, stageBefore: Int, incorrectAnswers: Int) {
        self.itemID = itemID
        self.stageBefore = stageBefore
        self.incorrectAnswers = incorrectAnswers
    }

    /// Correct only if no wrong answer was given for the item in this session.
    public var isCorrect: Bool { incorrectAnswers == 0 }

    /// The stage the item moves to (design §3).
    public var stageAfter: Int {
        SRSEngine.newStage(stage: stageBefore, incorrectAnswers: incorrectAnswers)
    }
}

/// Where a quiz stands.
public enum QuizPhase: Sendable, Equatable {
    /// `current` is waiting for an answer.
    case asking
    /// The answer to `current` was judged right or wrong; waiting for `advance()`.
    case feedback
    /// No question is left, or the learner ended the quiz.
    case finished
}

/// What `submit` and `addSynonym` report back.
public struct Submission: Sendable, Equatable {
    public let outcome: AnswerOutcome
    /// Set when this answer completed its item: all required facets are answered. The app saves
    /// it right away (R5.9, R11.4). Every item is reported exactly once.
    public let completed: ItemResult?

    public init(outcome: AnswerOutcome, completed: ItemResult? = nil) {
        self.outcome = outcome
        self.completed = completed
    }
}
