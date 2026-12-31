import Foundation

/// The placement test (R14, design §11) as a state machine:
///
///     asking ──submit──▶ feedback ──advance──▶ asking … ──▶ finished
///        └─ a wrong-script answer stays in `asking` (retry, not counted)
///
/// It **probes** single levels. A probe asks a random sample of `sampleSize` words of the level
/// as Meaning questions; `passMark` right answers pass it, and it fails as soon as passing is
/// no longer possible. Which level comes next is a search, so a learner can reach level 90 of
/// 100 in about a dozen probes:
///
/// 1. **Jump**: levels 1, 2, 4, 8, 16, … (doubling), then the last level, while probes pass.
/// 2. **Narrow**: after the first failed probe, bisect between the highest passed and the
///    lowest failed level until they are at most `precision` levels apart.
///
/// Every level up to the highest passed one counts as known (`passedLevels`), also the ones
/// that were jumped over. The test starts with multiple choice and switches to typing the German
/// meaning for good after `typingStreak` right answers in a row. Answers are never requeued.
/// The test knows nothing about progress: the app applies `passedLevels` only when the learner
/// confirms (R14.5).
public struct PlacementTest: Sendable {
    public static let sampleSize = 5
    public static let passMark = 4
    public static let typingStreak = 3
    /// The search stops when the lowest failed level is at most this far above the highest
    /// passed one; the learner then starts right after the highest passed level.
    public static let precision = 2

    private let levels: [Level]
    private let locale: String
    private var rng: AnyRandomGenerator
    /// Index into `levels` of the level being probed.
    private var levelIndex = 0
    /// Index of the highest passed level; -1 before any pass.
    private var highestPassed = -1
    /// Index of the lowest failed level; nil while still jumping.
    private var lowestFailed: Int?
    private var sample: [ContentItem] = []
    private var sampleIndex = 0
    private var correctInLevel = 0
    private var wrongInLevel = 0
    private var streak = 0
    private var presentedCount = 0
    private var probesDone = 0

    public private(set) var phase: QuizPhase = .finished
    public private(set) var current: Question?
    /// The outcome shown during `feedback`; `nil` in the other phases.
    public private(set) var lastOutcome: AnswerOutcome?
    /// True once the learner answered `typingStreak` times right in a row (or from the start).
    public private(set) var isTyping: Bool
    /// The streak a wrong answer ended, for `retypeLast()`.
    private var streakBefore = 0

    /// - Parameters:
    ///   - levels: the content's levels in order (`Content.levels`).
    ///   - locale: the content locale for meanings.
    ///   - typed: type from the first question on ("Immer schreiben", R10.6).
    public init<R: RandomNumberGenerator & Sendable>(levels: [Level], locale: String, rng: R, typed: Bool = false) {
        isTyping = typed
        self.levels = levels.filter { !$0.items.isEmpty }
        self.locale = locale
        self.rng = AnyRandomGenerator(rng)
        startProbe(at: 0)
    }

    /// Levels counted as known: every level up to the highest passed probe, ascending.
    public var passedLevels: [Int] {
        highestPassed < 0 ? [] : levels[0...highestPassed].map(\.level)
    }

    /// The level being probed; after the end the last one probed.
    public var currentLevel: Int? {
        levels.indices.contains(levelIndex) ? levels[levelIndex].level : levels.last?.level
    }

    /// The level the learner starts at: the first level after the known ones. `nil` when every
    /// level counts as known.
    public var startLevel: Int? {
        levels.indices.contains(highestPassed + 1) ? levels[highestPassed + 1].level : nil
    }

    /// Number of levels in the test.
    public var levelCount: Int { levels.count }

    /// 0…1, an estimate: probes done against the probes a full search needs. 1 when finished.
    public var progress: Double {
        guard phase != .finished, !levels.isEmpty else { return 1 }
        let inProbe = sample.isEmpty ? 0 : Double(sampleIndex) / Double(sample.count)
        return min(0.95, (Double(probesDone) + inProbe) / Double(Self.estimatedProbes(levelCount: levels.count)))
    }

    /// Jump probes up to the last level plus the bisection after them.
    static func estimatedProbes(levelCount: Int) -> Int {
        guard levelCount > 1 else { return 1 }
        let jumps = Int(log2(Double(levelCount - 1)).rounded(.down)) + 2
        let narrow = max(0, Int(log2(Double(levelCount) / 2 / Double(precision)).rounded(.up)))
        return jumps + narrow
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
            streakBefore = streak
            streak = 0
        }
        return outcome
    }

    /// True right after a wrong typed answer: `retypeLast()` can take it back (R5.11, R14.3).
    public var canRetypeLast: Bool {
        phase == .feedback && current?.mode == .typingGerman && lastOutcome == .wrong(diff: nil)
    }

    /// "Nochmal tippen": takes the wrong typed answer back and asks the same question again. The
    /// probe is only decided in `advance()`, so a level this answer would have failed goes on.
    /// Returns false (and changes nothing) unless `canRetypeLast`.
    @discardableResult
    public mutating func retypeLast() -> Bool {
        guard canRetypeLast else { return false }
        sampleIndex -= 1
        wrongInLevel -= 1
        streak = streakBefore
        phase = .asking
        lastOutcome = nil
        return true
    }

    /// Leaves `feedback`: the next question, the next probe, or the end.
    public mutating func advance() {
        guard phase == .feedback else { return }
        let passMark = min(Self.passMark, sample.count)
        if correctInLevel >= passMark {
            highestPassed = max(highestPassed, levelIndex)
            finishProbe()
        } else if wrongInLevel > sample.count - passMark {
            lowestFailed = min(lowestFailed ?? levelIndex, levelIndex)
            finishProbe()
        } else {
            present()
        }
    }

    /// The learner leaves (R14.4): what the probes so far decided is kept.
    public mutating func end() {
        phase = .finished
        current = nil
        lastOutcome = nil
    }

    private mutating func finishProbe() {
        probesDone += 1
        if let next = nextProbe() {
            startProbe(at: next)
        } else {
            end()
        }
    }

    /// The next level index to probe, or nil when the search is done.
    private func nextProbe() -> Int? {
        let last = levels.count - 1
        guard let failed = lowestFailed else {
            // Jumping: 0, 1, 3, 7, 15, … (levels 1, 2, 4, 8, 16, …), then the last level.
            guard highestPassed < last else { return nil }
            return min(last, (highestPassed + 1) * 2 - 1)
        }
        guard failed - highestPassed > Self.precision else { return nil }
        return (highestPassed + failed) / 2
    }

    private mutating func startProbe(at index: Int) {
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
        // Distractors from the probed level and its neighbours (similar difficulty), all counting
        // as "started" so the same word class is preferred (design §5 tier 1).
        let pool = levels[max(0, levelIndex - 1)...min(levels.count - 1, levelIndex + 1)].flatMap(\.items)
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
