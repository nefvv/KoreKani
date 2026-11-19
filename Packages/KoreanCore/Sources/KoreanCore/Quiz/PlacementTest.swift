import Foundation

/// The placement test (R14, design §11) as a state machine:
///
///     asking ──submit──▶ feedback ──advance──▶ asking … ──▶ finished
///        └─ a wrong-script answer stays in `asking` (retry, not counted)
///
/// Goes through the levels in order. Per level it asks a random sample of `sampleSize` words as
/// Meaning questions; `passMark` right answers pass the level, and as soon as passing is no
/// longer possible the level fails and the test ends. It starts with multiple choice and
/// switches to typing the German meaning for good after `typingStreak` right answers in a row.
/// Answers are never requeued. The test knows nothing about progress: the app applies
/// `passedLevels` only when the learner confirms (R14.5).
public struct PlacementTest: Sendable {
    public static let sampleSize = 5
    public static let passMark = 4
    public static let typingStreak = 3

    private let levels: [Level]
    private let locale: String
    private var rng: AnyRandomGenerator
    /// Index into `levels` of the level being tested.
    private var levelIndex = 0
    private var sample: [ContentItem] = []
    private var sampleIndex = 0
    private var correctInLevel = 0
    private var wrongInLevel = 0
    private var streak = 0
    private var presentedCount = 0

    public private(set) var phase: QuizPhase = .finished
    public private(set) var current: Question?
    /// The outcome shown during `feedback`; `nil` in the other phases.
    public private(set) var lastOutcome: AnswerOutcome?
    /// Levels passed so far, ascending; always 1…k of the content's levels.
    public private(set) var passedLevels: [Int] = []
    /// True once the learner answered `typingStreak` times right in a row.
    public private(set) var isTyping = false

    /// - Parameters:
    ///   - levels: the content's levels in order (`Content.levels`).
    ///   - locale: the content locale for meanings.
    public init<R: RandomNumberGenerator & Sendable>(levels: [Level], locale: String, rng: R) {
        self.levels = levels.filter { !$0.items.isEmpty }
        self.locale = locale
        self.rng = AnyRandomGenerator(rng)
        startLevel(at: 0)
    }

    /// The level of the current question; after the end the last one tested.
    public var currentLevel: Int? {
        levels.indices.contains(levelIndex) ? levels[levelIndex].level : levels.last?.level
    }

    /// The level the learner starts at: the first level that was not passed. `nil` when every
    /// level was passed.
    public var startLevel: Int? {
        levels.first { !passedLevels.contains($0.level) }?.level
    }

    /// Number of levels in the test.
    public var levelCount: Int { levels.count }

    /// 0…1: decided levels plus the share of the current level's sample. 1 when finished.
    public var progress: Double {
        guard phase != .finished, !levels.isEmpty else { return 1 }
        let inLevel = sample.isEmpty ? 0 : Double(sampleIndex) / Double(sample.count)
        return (Double(levelIndex) + inLevel) / Double(levels.count)
    }

    /// Judges the answer to `current` → `feedback`. A typed answer in Hangul is a retry
    /// (`.wrongScript`, R6.5): the phase stays `asking`. Returns `nil` (and changes nothing)
    /// when the phase is not `asking`.
    @discardableResult
    public mutating func submit(_ answer: Answer) -> AnswerOutcome? {
        guard phase == .asking, let question = current else { return nil }
        let outcome = judge(answer, to: question)
        guard !outcome.isRetry else { return outcome }

        phase = .feedback
        lastOutcome = outcome
        sampleIndex += 1
        if outcome.isCorrect {
            correctInLevel += 1
            streak += 1
            if streak >= Self.typingStreak { isTyping = true }
        } else {
            wrongInLevel += 1
            streak = 0
        }
        return outcome
    }

    /// Leaves `feedback`: the next question, the next level, or the end.
    public mutating func advance() {
        guard phase == .feedback else { return }
        let passMark = min(Self.passMark, sample.count)
        if correctInLevel >= passMark {
            passedLevels.append(levels[levelIndex].level)
            startLevel(at: levelIndex + 1)
        } else if wrongInLevel > sample.count - passMark {
            end()
        } else {
            present()
        }
    }

    /// The learner leaves (R14.4): levels decided so far are kept.
    public mutating func end() {
        phase = .finished
        current = nil
        lastOutcome = nil
    }

    private mutating func startLevel(at index: Int) {
        levelIndex = index
        guard levels.indices.contains(index) else {
            end()
            return
        }
        var items = levels[index].items
        items.shuffle(using: &rng)
        sample = Array(items.prefix(Self.sampleSize))
        sampleIndex = 0
        correctInLevel = 0
        wrongInLevel = 0
        present()
    }

    private mutating func present() {
        let item = sample[sampleIndex]
        presentedCount += 1
        lastOutcome = nil
        phase = .asking
        if isTyping {
            current = Question(id: presentedCount, item: item, facet: .meaning, mode: .typingGerman, prompt: item.korean)
            return
        }
        // Distractors from every level tested so far, all counting as "started" so the same
        // word class is preferred (design §5 tier 1).
        let pool = levels.prefix(levelIndex + 1).flatMap(\.items)
        let options = DistractorPicker.options(
            for: item,
            unlockedItems: pool,
            stages: [:],
            lessonBatch: Set(pool.map(\.id)),
            locale: locale,
            using: &rng
        )
        current = Question(id: presentedCount, item: item, facet: .meaning, mode: .multipleChoice, prompt: item.korean, options: options)
    }

    private func judge(_ answer: Answer, to question: Question) -> AnswerOutcome {
        switch answer {
        case .choice(let itemID):
            return itemID == question.itemID ? .correct : .wrong(diff: nil)
        case .text(let text):
            switch GermanAnswerChecker.check(text, item: question.item, locale: locale) {
            case .correct: return .correct
            case .correctWithTypo(let matched): return .correctWithTypo(matched: matched)
            case .wrong: return .wrong(diff: nil)
            case .wrongScript: return .wrongScript
            }
        }
    }
}
