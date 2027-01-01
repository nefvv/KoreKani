import Foundation

/// A review session as a state machine (design §6, R5).
///
///     asking ──submit──▶ feedback ──advance──▶ asking … ──▶ finished
///        └─ submit with a wrong-script / other-item answer stays in `asking` (retry)
///
/// - Questions come from an active window of at most `windowSize` items. The next question is
///   a random unanswered one from the window, preferring a different item than the last
///   question when possible. A completed item leaves the window, which is refilled from the
///   remaining items. The items themselves are taken in random order (R5.2).
/// - A wrong answer counts `incorrect += 1` for the item and puts the question back; it is
///   asked again at least 3 questions later when that is possible (R5.7).
/// - An item's result is determined when all its required facets are answered correctly. It is
///   reported once, through the `Submission` that completed it, and appended to `results`.
public struct ReviewSession: Sendable {
    /// Identifies one planned question: the item (index into `records`) and its plan position.
    private struct QuestionKey: Equatable {
        let item: Int
        let planIndex: Int
    }

    private struct PendingQuestion {
        let key: QuestionKey
        /// The first question id at which it may be presented (again).
        var availableFrom = 0
    }

    private struct ItemRecord {
        var entry: ReviewEntry
        var unansweredCount: Int
        var incorrect = 0
    }

    /// Questions that must come in between before a wrongly answered one is asked again.
    private static let requeueGap = 3

    /// The first stage with listening questions (R25.2): before it, the written word is still new.
    public static let listeningStage = 3

    /// The first stage with gap sentences (R28.2), as for listening questions.
    public static let clozeStage = 3

    private let context: QuizContext
    private let windowSize: Int
    /// Items whose Meaning question may be a listening question (R25); empty when that is off.
    private let listeningItems: Set<String>
    /// Some Recall questions show the example sentence with a gap (R28).
    private let usesCloze: Bool
    private var rng: AnyRandomGenerator
    /// All items in session order (shuffled once at the start).
    private var records: [ItemRecord]
    /// Index into `records` of the next item that has not entered the window yet.
    private var nextWaiting = 0
    /// Items (indices into `records`) of the active window.
    private var window: [Int] = []
    /// Unanswered questions of the window items.
    private var pending: [PendingQuestion] = []
    private var totalFacets: Int
    private var answeredFacets = 0
    private var presentedCount = 0
    private var lastItem: Int?
    private var currentKey: QuestionKey?
    /// The wrong typed answer that is shown right now, until it was taken back or accepted.
    private var wrongText: String?

    public private(set) var phase: QuizPhase = .finished
    public private(set) var current: Question?
    public private(set) var lastOutcome: AnswerOutcome?
    public private(set) var results: [ItemResult] = []

    /// - Parameters:
    ///   - entries: the items due at session start with their plans. Entries with an empty plan
    ///     are ignored.
    ///   - context: unlocked items and their stages, for distractors, tiles and the
    ///     other-item check.
    ///   - rng: source of all randomness of the session.
    ///   - windowSize: size of the active window (design §6: 10).
    ///   - listening: ask about half of the Meaning questions by ear (R25.2). The app passes `true`
    ///     only when the setting is on and the device has a Korean voice.
    ///   - cloze: show about half of the Recall questions with a gap sentence (R28.2).
    public init<R: RandomNumberGenerator & Sendable>(entries: [ReviewEntry], context: QuizContext, rng: R, windowSize: Int = 10, listening: Bool = false, cloze: Bool = false) {
        var generator = AnyRandomGenerator(rng)
        var reviewed = entries.filter { !$0.plan.isEmpty }
        reviewed.shuffle(using: &generator)

        self.context = context
        self.windowSize = max(1, windowSize)
        usesCloze = cloze
        if listening {
            let old = reviewed.filter { $0.state.stage >= Self.listeningStage }.map(\.item.id)
            listeningItems = Set(old).subtracting(KoreanSound.soundAlikes(in: context.unlockedItems))
        } else {
            listeningItems = []
        }
        self.rng = generator
        records = reviewed.map { ItemRecord(entry: $0, unansweredCount: $0.plan.count) }
        totalFacets = reviewed.reduce(0) { $0 + $1.plan.count }

        fillWindow()
        presentNextOrFinish()
    }

    /// True during `feedback` right after a wrong answer to a typing question (German or Korean
    /// typing – never multiple choice or tiles): `retypeLast()` can take it back (R5.11).
    /// The session does not know the "Nochmal tippen erlauben" setting; the app checks it.
    public var canRetypeLast: Bool {
        phase == .feedback && wrongText != nil
    }

    /// Number of items in the session (after `wrapUp()` only those that are still asked).
    public var totalItems: Int {
        records.count
    }

    /// Items that have not entered the active window yet: what `wrapUp()` would leave for later.
    public var waitingItems: Int {
        records.count - nextWaiting
    }

    /// "Letzte 10" (R5.12): the session ends with the items of the active window (at most
    /// `windowSize`), so every word already begun gets its missing facets asked. Items that were
    /// not shown yet leave the session unanswered and stay due. The current question, its
    /// feedback and everything already answered are untouched.
    ///
    /// Returns the number of items left to finish. Does nothing more when called again.
    @discardableResult
    public mutating func wrapUp() -> Int {
        guard phase != .finished else { return 0 }
        let dropped = records[nextWaiting...]
        totalFacets -= dropped.reduce(0) { $0 + $1.entry.plan.count }
        records.removeSubrange(nextWaiting...)
        return window.count
    }

    /// Answered facets divided by all required facets, 0…1. 1 for an empty session.
    public var progress: Double {
        totalFacets == 0 ? 1 : Double(answeredFacets) / Double(totalFacets)
    }

    /// Judges the answer to `current`.
    ///
    /// - `.correct` / `.correctWithTypo`: the facet is answered → `feedback`.
    /// - `.wrong`: `incorrect += 1`, the question is requeued → `feedback`.
    /// - `.wrongScript` / `.otherItem`: nothing changes, the phase stays `asking`.
    ///
    /// Multiple choice is answered with `.choice`, typing and tiles with `.text`. Meaning text
    /// answers are checked with `GermanAnswerChecker` (including the entry's user synonyms),
    /// Recall text answers with `KoreanAnswerChecker`.
    ///
    /// Returns `nil` (and changes nothing) when the phase is not `asking`.
    @discardableResult
    public mutating func submit(_ answer: Answer) -> Submission? {
        guard phase == .asking, let question = current, let key = currentKey else { return nil }

        let outcome = judge(answer, to: question, userSynonyms: records[key.item].entry.state.userSynonyms)
        guard !outcome.isRetry else { return Submission(outcome: outcome) }

        phase = .feedback
        lastOutcome = outcome
        if outcome.isCorrect {
            return Submission(outcome: outcome, completed: markAnswered(key))
        }
        records[key.item].incorrect += 1
        if let index = pending.firstIndex(where: { $0.key == key }) {
            pending[index].availableFrom = question.id + Self.requeueGap + 1
        }
        if question.mode.isTyping, case .text(let text) = answer { wrongText = text }
        return Submission(outcome: outcome)
    }

    /// "Nochmal tippen" (R5.11): takes the wrong typed answer back as if it had never been given –
    /// `incorrect -= 1`, no waiting time – and asks the same question again (same id, phase
    /// `asking`). It can be used again after the next wrong answer.
    ///
    /// Returns false (and changes nothing) unless `canRetypeLast` is true.
    @discardableResult
    public mutating func retypeLast() -> Bool {
        guard canRetypeLast, let key = currentKey else { return false }
        takeBackWrongAnswer(key)
        phase = .asking
        lastOutcome = nil
        return true
    }

    /// "Synonym hinzufügen" (R7.9): accepts `synonym` for the current item from now on.
    ///
    /// With `acceptsLast`, a wrong typed Meaning answer that is right with the new synonym counts
    /// as correct: the facet is answered, the phase stays `feedback`, `lastOutcome` becomes
    /// `.correct` and the submission is returned. Otherwise returns `nil`.
    @discardableResult
    public mutating func addSynonym(_ synonym: String, acceptsLast: Bool = true) -> Submission? {
        guard phase != .finished, let key = currentKey, let question = current else { return nil }
        records[key.item].entry.addSynonym(synonym)
        guard acceptsLast, canRetypeLast, question.facet == .meaning, let wrongText,
              judge(.text(wrongText), to: question, userSynonyms: records[key.item].entry.state.userSynonyms).isCorrect
        else { return nil }
        takeBackWrongAnswer(key)
        lastOutcome = .correct
        return Submission(outcome: .correct, completed: markAnswered(key))
    }

    private mutating func takeBackWrongAnswer(_ key: QuestionKey) {
        wrongText = nil
        records[key.item].incorrect -= 1
        if let index = pending.firstIndex(where: { $0.key == key }) { pending[index].availableFrom = 0 }
    }

    /// Leaves `feedback`: picks the next question, or finishes when none is left.
    /// Does nothing in the other phases.
    public mutating func advance() {
        guard phase == .feedback else { return }
        presentNextOrFinish()
    }

    /// The learner ends the session (R5.9). Items with a determined result are in `results`;
    /// partly answered items are not reported and stay due.
    public mutating func end() {
        finish()
    }

    // MARK: - Window and picking

    private mutating func fillWindow() {
        while window.count < windowSize, nextWaiting < records.count {
            let item = nextWaiting
            window.append(item)
            pending += records[item].entry.plan.indices.map {
                PendingQuestion(key: QuestionKey(item: item, planIndex: $0))
            }
            nextWaiting += 1
        }
    }

    /// Marks the question answered. Returns the item's result when this completed it.
    private mutating func markAnswered(_ key: QuestionKey) -> ItemResult? {
        pending.removeAll { $0.key == key }
        answeredFacets += 1
        records[key.item].unansweredCount -= 1

        let record = records[key.item]
        guard record.unansweredCount == 0 else { return nil }
        let result = ItemResult(itemID: record.entry.item.id, stageBefore: record.entry.state.stage, incorrectAnswers: record.incorrect)
        results.append(result)
        window.removeAll { $0 == key.item }
        fillWindow()
        return result
    }

    private mutating func presentNextOrFinish() {
        guard let key = pickNext() else {
            finish()
            return
        }
        presentedCount += 1
        current = makeQuestion(id: presentedCount, for: key)
        currentKey = key
        lastItem = key.item
        phase = .asking
        lastOutcome = nil
        wrongText = nil
    }

    /// A random pending question, preferring one whose cool-down is over and that belongs to a
    /// different item than the last question. The cool-down is relaxed before the item
    /// preference; among questions of the same item, cooled-down ones still come first.
    private mutating func pickNext() -> QuestionKey? {
        let nextID = presentedCount + 1
        let lastItem = lastItem
        let isReady = { (question: PendingQuestion) in question.availableFrom <= nextID }
        let isOtherItem = { (question: PendingQuestion) in question.key.item != lastItem }
        let preferences: [(PendingQuestion) -> Bool] = [
            { isReady($0) && isOtherItem($0) },
            isOtherItem,
            isReady,
            { _ in true },
        ]
        for preference in preferences {
            let candidates = pending.filter(preference)
            if let pick = candidates.randomElement(using: &rng) {
                return pick.key
            }
        }
        return nil
    }

    private mutating func finish() {
        phase = .finished
        current = nil
        currentKey = nil
        lastOutcome = nil
        wrongText = nil
    }

    // MARK: - Questions and answers

    private mutating func makeQuestion(id: Int, for key: QuestionKey) -> Question {
        let item = records[key.item].entry.item
        let planned = records[key.item].entry.plan[key.planIndex]
        let prompt = planned.facet == .meaning ? item.korean : item.recallPrompt(for: context.locale)

        var options: [ChoiceOption] = []
        var tiles: [Tile] = []
        switch planned.mode {
        case .multipleChoice:
            options = DistractorPicker.options(
                for: item,
                unlockedItems: context.unlockedItems,
                stages: context.stages,
                locale: context.locale,
                meaningKeys: context.meaningKeys,
                using: &rng
            )
        case .syllableTiles:
            tiles = TileGenerator.tiles(for: item, unlockedItems: context.unlockedItems, using: &rng)
        case .typingGerman, .typingKorean:
            break
        }
        return Question(
            id: id, item: item, facet: planned.facet, mode: planned.mode, prompt: prompt,
            options: options, tiles: tiles, isListening: asksByEar(key, item: item, facet: planned.facet),
            cloze: gapSentence(key, item: item, facet: planned.facet)
        )
    }

    /// R28.2: at random, and only words that stand unchanged in their sentence: the answer stays the word itself.
    private mutating func gapSentence(_ key: QuestionKey, item: ContentItem, facet: Facet) -> ClozeSentence? {
        guard usesCloze, facet == .recall, records[key.item].entry.state.stage >= Self.clozeStage,
              let cloze = ClozeSentence.make(from: item, locale: context.locale), cloze.isDictionaryForm
        else { return nil }
        return Bool.random(using: &rng) ? cloze : nil
    }

    /// R25.2: at random, and only the first time: after a wrong answer the word is shown.
    private mutating func asksByEar(_ key: QuestionKey, item: ContentItem, facet: Facet) -> Bool {
        guard facet == .meaning, listeningItems.contains(item.id),
              pending.first(where: { $0.key == key })?.availableFrom == 0
        else { return false }
        return Bool.random(using: &rng)
    }

    private func judge(_ answer: Answer, to question: Question, userSynonyms: [String]) -> AnswerOutcome {
        switch (question.mode, answer) {
        case let (.multipleChoice, .choice(itemID)):
            return itemID == question.itemID ? .correct : .wrong(diff: nil)
        case (.multipleChoice, .text), (_, .choice):
            return .wrong(diff: nil)
        case let (_, .text(text)):
            switch question.facet {
            case .meaning:
                return outcome(of: GermanAnswerChecker.check(text, item: question.item, locale: context.locale, userSynonyms: userSynonyms))
            case .recall:
                return outcome(of: KoreanAnswerChecker.check(text, item: question.item, locale: context.locale, unlockedItems: context.unlockedItems))
            }
        }
    }

    private func outcome(of result: GermanCheckResult) -> AnswerOutcome {
        switch result {
        case .correct: .correct
        case let .correctWithTypo(matched): .correctWithTypo(matched: matched)
        case .wrong: .wrong(diff: nil)
        case .wrongScript: .wrongScript
        }
    }

    private func outcome(of result: KoreanCheckResult) -> AnswerOutcome {
        switch result {
        case .correct: .correct
        case let .wrong(diff): .wrong(diff: diff)
        case .wrongScript: .wrongScript
        case let .otherItem(hint): .otherItem(hint: hint)
        }
    }
}

/// Type-erases the injected generator so the quiz types need no generic parameter. It keeps
/// value semantics: a copied session continues with its own copy of the generator state.
/// The generator must be `Sendable` so the sessions are `Sendable` value types.
struct AnyRandomGenerator: RandomNumberGenerator, Sendable {
    private var base: any RandomNumberGenerator & Sendable

    init(_ base: some RandomNumberGenerator & Sendable) {
        self.base = base
    }

    mutating func next() -> UInt64 {
        base.next()
    }
}
