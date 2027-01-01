import Testing
import Foundation
@testable import KoreanCore

@Suite struct ReviewSessionTests {
    private static let locale = "de"
    private static let fillers = TestSupport.fillerWords(12, prefix: "rvw")

    private static let meaningChoice = PlannedQuestion(facet: .meaning, mode: .multipleChoice)
    private static let meaningTyping = PlannedQuestion(facet: .meaning, mode: .typingGerman)
    private static let recallTyping = PlannedQuestion(facet: .recall, mode: .typingKorean)
    private static let recallTiles = PlannedQuestion(facet: .recall, mode: .syllableTiles)

    // MARK: Fixtures

    private func entry(_ item: ContentItem, stage: Int, plan: [PlannedQuestion]? = nil, synonyms: [String] = []) -> ReviewEntry {
        var state = TestSupport.state(item.id, stage: stage)
        state.userSynonyms = synonyms
        let plan = plan ?? FacetPlanner.plan(stage: stage, koreanKeyboardAvailable: true, preferTiles: false)
        return ReviewEntry(item: item, state: state, plan: plan)
    }

    private func context(_ unlocked: [ContentItem], entries: [ReviewEntry]) -> QuizContext {
        let stages = Dictionary(entries.map { ($0.item.id, $0.state.stage) }, uniquingKeysWith: { first, _ in first })
        return QuizContext(locale: Self.locale, unlockedItems: unlocked, stages: stages)
    }

    private func makeSession(_ entries: [ReviewEntry], unlocked: [ContentItem]? = nil, seed: UInt64 = 1, windowSize: Int = 10) -> ReviewSession {
        let unlocked = unlocked ?? Self.fillers
        return ReviewSession(entries: entries, context: context(unlocked, entries: entries), rng: SeededGenerator(seed: seed), windowSize: windowSize)
    }

    private func fillerEntries(_ count: Int, stage: Int) -> [ReviewEntry] {
        Self.fillers.prefix(count).map { entry($0, stage: stage) }
    }

    private func bundledLevelOne() throws -> [ContentItem] {
        try #require(TestSupport.bundledContent().level(number: 1)).items
    }

    // MARK: Answering helpers

    private func correctAnswer(for question: Question) -> Answer {
        switch question.mode {
        case .multipleChoice: .choice(itemID: question.itemID)
        case .typingGerman: .text(question.item.meaning(for: Self.locale).primary)
        case .typingKorean: .text(question.item.korean)
        case .syllableTiles: .text(TileGenerator.answer(from: placedTiles(spelling: question.item.korean, from: question.tiles)))
        }
    }

    private func wrongAnswer(for question: Question) -> Answer {
        switch question.mode {
        case .multipleChoice:
            .choice(itemID: question.options.first { $0.itemID != question.itemID }?.itemID ?? "w.none")
        case .typingGerman: .text("Quatschwort")
        case .typingKorean, .syllableTiles: .text("뷁")
        }
    }

    /// The tiles a learner would place to spell `korean`, by id.
    private func placedTiles(spelling korean: String, from tiles: [Tile]) -> [Tile] {
        var unused = tiles
        return Hangul.syllables(korean).compactMap { syllable in
            guard let index = unused.firstIndex(where: { $0.syllable == syllable }) else { return nil }
            return unused.remove(at: index)
        }
    }

    private struct Run {
        var presented: [Question] = []
        var completed: [ItemResult] = []
    }

    /// Drives the session to its end. `answerWrong` decides per question whether to answer it
    /// wrong; every wrong answer is checked to be counted, every completion is collected.
    private func drive(_ session: inout ReviewSession, answerWrong: (Question) -> Bool = { _ in false }) throws -> Run {
        var run = Run()
        var guardCount = 0
        while let question = session.current {
            guardCount += 1
            try #require(guardCount < 1000)
            #expect(session.phase == .asking)
            run.presented.append(question)
            let wrong = answerWrong(question)
            let givenSubmission = session.submit(wrong ? wrongAnswer(for: question) : correctAnswer(for: question))
            let submission = try #require(givenSubmission)
            #expect(submission.outcome.isCorrect == !wrong)
            #expect(session.phase == .feedback)
            if let result = submission.completed { run.completed.append(result) }
            session.advance()
        }
        #expect(session.phase == .finished)
        return run
    }

    private func wrongOnceEach() -> (Question) -> Bool {
        var seen: Set<String> = []
        return { question in seen.insert("\(question.itemID)/\(question.facet)").inserted }
    }

    // MARK: All correct

    @Test(arguments: [UInt64(1), 2, 3])
    func allCorrectSessionReportsEveryItemOnce(seed: UInt64) throws {
        let entries = Self.fillers.prefix(8).enumerated().map { entry($1, stage: $0 + 1) }
        var session = makeSession(entries, seed: seed)
        #expect(session.totalItems == 8)
        #expect(session.progress == 0)

        let run = try drive(&session)

        #expect(run.completed == session.results)
        #expect(session.results.count == entries.count)
        #expect(Set(session.results.map(\.itemID)) == Set(entries.map(\.item.id)))
        for entry in entries {
            let result = try #require(session.results.first { $0.itemID == entry.item.id })
            #expect(result.stageBefore == entry.state.stage)
            #expect(result.incorrectAnswers == 0)
        }
        #expect(run.presented.count == entries.reduce(0) { $0 + $1.plan.count })
        #expect(run.presented.map(\.id) == Array(1...run.presented.count))
        #expect(session.current == nil)
        #expect(session.lastOutcome == nil)
        #expect(session.progress == 1)
    }

    @Test func questionsFollowThePlanAndPrompts() throws {
        let items = try bundledLevelOne()
        let jeo = try #require(items.first { $0.korean == "저" })
        let entries = [entry(jeo, stage: 5)]
        var session = makeSession(entries, unlocked: items)
        let run = try drive(&session)
        let meaning = try #require(run.presented.first { $0.facet == .meaning })
        let recall = try #require(run.presented.first { $0.facet == .recall })
        #expect(meaning.prompt == "저")
        #expect(recall.prompt == jeo.recallPrompt(for: Self.locale))
    }

    @Test func stageFourAsksGermanTypingAndTiles() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 4)])
        let run = try drive(&session)
        #expect(Set(run.presented.map { PlannedQuestion(facet: $0.facet, mode: $0.mode) }) == [Self.meaningTyping, Self.recallTiles])
        let tiles = try #require(run.presented.first { $0.mode == .syllableTiles }).tiles
        #expect(tiles.count == 4)
        #expect(tiles.contains { $0.syllable == Character(Self.fillers[0].korean) })
        #expect(run.presented.allSatisfy { $0.options.isEmpty })
    }

    @Test func stageFiveAsksGermanAndKoreanTyping() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5)])
        let run = try drive(&session)
        #expect(Set(run.presented.map { PlannedQuestion(facet: $0.facet, mode: $0.mode) }) == [Self.meaningTyping, Self.recallTyping])
        #expect(run.presented.allSatisfy { $0.options.isEmpty && $0.tiles.isEmpty })
    }

    @Test func multipleChoiceOptionsComeFromUnlockedItemsWithoutLessonBatch() throws {
        let unlocked = Array(Self.fillers.prefix(5))
        let session = makeSession([entry(unlocked[0], stage: 1)], unlocked: unlocked)
        let question = try #require(session.current)
        #expect(question.options.count == 4)
        #expect(question.options.contains { $0.itemID == unlocked[0].id })
        #expect(question.options.allSatisfy { option in unlocked.contains { $0.id == option.itemID } })
    }

    @Test func entriesAreShuffled() {
        let entries = fillerEntries(8, stage: 1)
        let firstItems = Set((UInt64(1)...10).compactMap { makeSession(entries, seed: $0).current?.itemID })
        #expect(firstItems.count > 1)
    }

    @Test func sameSeedGivesTheSameSession() throws {
        let entries = fillerEntries(6, stage: 5)
        var a = makeSession(entries, seed: 77)
        var b = makeSession(entries, seed: 77)
        let runA = try drive(&a)
        let runB = try drive(&b)
        #expect(runA.presented == runB.presented)
    }

    // MARK: Requeue after wrong

    @Test(arguments: [UInt64(1), 2, 3, 4, 5], [1, 2, 4])
    func wrongAnswerIsRequeuedAtLeastThreeQuestionsLater(seed: UInt64, wrongAt: Int) throws {
        var session = makeSession(fillerEntries(6, stage: 5), seed: seed)
        var count = 0
        let run = try drive(&session) { _ in
            count += 1
            return count == wrongAt
        }
        let missed = run.presented[wrongAt - 1]
        let again = try #require(run.presented.dropFirst(wrongAt).firstIndex {
            $0.itemID == missed.itemID && $0.facet == missed.facet
        })
        #expect(again - (wrongAt - 1) >= 4)
        #expect(run.presented[again].id != missed.id)
        for result in session.results {
            #expect(result.incorrectAnswers == (result.itemID == missed.itemID ? 1 : 0))
        }
        #expect(session.results.count == 6)
    }

    @Test func wrongAnswerComesBackSoonerWhenTooFewOthersExist() throws {
        var session = makeSession(fillerEntries(2, stage: 1))
        let first = try #require(session.current)
        let givenSubmission = session.submit(wrongAnswer(for: first))
        let submission = try #require(givenSubmission)
        #expect(submission.outcome == .wrong(diff: nil))
        #expect(submission.completed == nil)
        #expect(session.lastOutcome == .wrong(diff: nil))
        session.advance()
        #expect(session.current?.itemID != first.itemID)
        let run = try drive(&session)
        #expect(run.presented.map(\.itemID).last == first.itemID)
        let result = try #require(session.results.first { $0.itemID == first.itemID })
        #expect(result.incorrectAnswers == 1)
    }

    @Test func repeatedWrongAnswersAddUp() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 6, plan: [Self.meaningTyping])])
        var misses = 3
        let run = try drive(&session) { _ in
            misses -= 1
            return misses >= 0
        }
        #expect(run.presented.count == 4)
        #expect(session.results == [ItemResult(itemID: Self.fillers[0].id, stageBefore: 6, incorrectAnswers: 3)])
    }

    @Test func wrongKoreanAnswerCarriesTheSyllableDiff() throws {
        let items = try bundledLevelOne()
        let uyu = try #require(items.first { $0.korean == "우유" })
        var session = makeSession([entry(uyu, stage: 5, plan: [Self.recallTyping])], unlocked: items)
        let givenSubmission = session.submit(.text("우우"))
        let submission = try #require(givenSubmission)
        #expect(submission.outcome == .wrong(diff: [1]))
    }

    @Test func mismatchedAnswerKindsAreWrong() throws {
        var choiceSession = makeSession([entry(Self.fillers[0], stage: 1)])
        #expect(choiceSession.submit(.text("Wort aa"))?.outcome == .wrong(diff: nil))

        var typingSession = makeSession([entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping])])
        #expect(typingSession.submit(.choice(itemID: Self.fillers[0].id))?.outcome == .wrong(diff: nil))
    }

    // MARK: Retry without penalty

    @Test(arguments: [
        (PlannedQuestion(facet: .meaning, mode: .typingGerman), "물"),
        (PlannedQuestion(facet: .recall, mode: .typingKorean), "mul"),
    ])
    func wrongScriptIsRetriedWithoutPenalty(planned: PlannedQuestion, input: String) throws {
        let items = try bundledLevelOne()
        let mul = try #require(items.first { $0.korean == "물" })
        var session = makeSession([entry(mul, stage: 5, plan: [planned])], unlocked: items)
        let question = try #require(session.current)

        let givenSubmission = session.submit(.text(input))
        let submission = try #require(givenSubmission)
        #expect(submission.outcome == .wrongScript)
        #expect(submission.completed == nil)
        #expect(session.phase == .asking)
        #expect(session.current == question)
        #expect(session.lastOutcome == nil)
        #expect(!session.canRetypeLast)

        session.submit(correctAnswer(for: question))
        #expect(session.results == [ItemResult(itemID: mul.id, stageBefore: 5, incorrectAnswers: 0)])
    }

    @Test func otherItemIsRetriedWithoutPenalty() throws {
        let items = try bundledLevelOne()
        let jeo = try #require(items.first { $0.korean == "저" })
        var session = makeSession([entry(jeo, stage: 6, plan: [Self.recallTyping])], unlocked: items)
        let question = try #require(session.current)

        let givenSubmission = session.submit(.text("나"))
        let submission = try #require(givenSubmission)
        #expect(submission.outcome == .otherItem(hint: jeo.recallPrompt(for: Self.locale)))
        #expect(session.phase == .asking)
        #expect(session.current?.id == question.id)
        #expect(session.progress == 0)

        session.submit(.text("저"))
        #expect(session.results.first?.incorrectAnswers == 0)
    }

    // MARK: User synonyms

    @Test func userSynonymsAreAcceptedForMeaning() throws {
        let items = try bundledLevelOne()
        let mul = try #require(items.first { $0.korean == "물" })
        var session = makeSession([entry(mul, stage: 5, plan: [Self.meaningTyping], synonyms: ["Leitungswasser"])], unlocked: items)
        let givenSubmission = session.submit(.text("Leitungswasser"))
        let submission = try #require(givenSubmission)
        #expect(submission.outcome == .correct)
        #expect(submission.completed?.incorrectAnswers == 0)
    }

    @Test func germanTypoIsCorrectWithTypo() throws {
        let items = try bundledLevelOne()
        let uyu = try #require(items.first { $0.korean == "우유" })
        var session = makeSession([entry(uyu, stage: 5, plan: [Self.meaningTyping])], unlocked: items)
        #expect(session.submit(.text("Milc"))?.outcome == .correctWithTypo(matched: "Milch"))
        #expect(!session.canRetypeLast)
    }

    @Test func acceptedKoreanAlternativeIsCorrect() throws {
        let items = try bundledLevelOne()
        let aniyo = try #require(items.first { $0.korean == "아니요" })
        var session = makeSession([entry(aniyo, stage: 5, plan: [Self.recallTyping])], unlocked: items)
        #expect(session.submit(.text("아뇨"))?.outcome == .correct)
    }

    // MARK: "Nochmal tippen" and new synonyms

    @Test(arguments: [PlannedQuestion(facet: .meaning, mode: .typingGerman), PlannedQuestion(facet: .recall, mode: .typingKorean)])
    func retypingTakesTheWrongAnswerBack(planned: PlannedQuestion) throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5, plan: [planned])])
        let question = try #require(session.current)
        for _ in 0..<2 {
            session.submit(wrongAnswer(for: question))
            #expect(session.canRetypeLast)
            #expect(session.retypeLast() == true)
            #expect(session.phase == .asking)
            #expect(session.lastOutcome == nil)
            #expect(session.current == question)
            #expect(!session.canRetypeLast)
        }
        #expect(session.retypeLast() == false)

        let submission = session.submit(correctAnswer(for: question))
        #expect(submission?.completed == ItemResult(itemID: Self.fillers[0].id, stageBefore: 5, incorrectAnswers: 0))
        session.advance()
        #expect(session.phase == .finished)
    }

    @Test func aWrongAnswerAfterRetypingCountsOnce() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping])])
        let question = try #require(session.current)
        session.submit(wrongAnswer(for: question))
        session.retypeLast()
        session.submit(wrongAnswer(for: question))
        session.advance()
        let again = try #require(session.current)
        let submission = session.submit(correctAnswer(for: again))
        #expect(submission?.completed?.incorrectAnswers == 1)
    }

    @Test func aNewSynonymAcceptsTheWrongAnswer() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping])])
        session.submit(.text("Eigenwort"))
        #expect(session.lastOutcome == .wrong(diff: nil))
        let submission = session.addSynonym("Eigenwort")
        #expect(submission?.completed == ItemResult(itemID: Self.fillers[0].id, stageBefore: 5, incorrectAnswers: 0))
        #expect(session.lastOutcome == .correct)
        #expect(!session.canRetypeLast)
        session.advance()
        #expect(session.phase == .finished)
    }

    @Test func aNewSynonymLeavesOtherAnswersAlone() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping])])
        session.submit(.text("ganz falsch"))
        #expect(session.addSynonym("Eigenwort") == nil, "another word than the answer")
        #expect(session.lastOutcome == .wrong(diff: nil))
        #expect(session.addSynonym("ganz falsch", acceptsLast: false) == nil, "corrections are switched off")
        #expect(session.lastOutcome == .wrong(diff: nil))
        session.advance()
        #expect(session.submit(.text("Eigenwort"))?.outcome == .correct)
        #expect(session.addSynonym("Noch eins") == nil, "already right")
        #expect(session.results.count == 1)
    }

    @Test func aGermanSynonymNeverAcceptsAKoreanAnswer() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5, plan: [Self.recallTyping])])
        let question = try #require(session.current)
        session.submit(wrongAnswer(for: question))
        #expect(session.addSynonym("Eigenwort") == nil)
        #expect(session.canRetypeLast)
    }

    @Test(arguments: [PlannedQuestion(facet: .meaning, mode: .multipleChoice), PlannedQuestion(facet: .recall, mode: .syllableTiles)])
    func retypingIsRefusedAfterTapModes(planned: PlannedQuestion) throws {
        var session = makeSession([entry(Self.fillers[0], stage: 3, plan: [planned])])
        let question = try #require(session.current)
        session.submit(wrongAnswer(for: question))
        #expect(!session.canRetypeLast)
        #expect(session.retypeLast() == false)
        #expect(session.lastOutcome == .wrong(diff: question.mode == .syllableTiles ? [0] : nil))
        session.advance()
        #expect(session.current?.itemID == question.itemID)
    }

    @Test func retypingIsRefusedAfterCorrectAnswerAndWhileAsking() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping, Self.recallTyping])])
        #expect(!session.canRetypeLast)
        #expect(session.retypeLast() == false)
        let question = try #require(session.current)
        session.submit(correctAnswer(for: question))
        #expect(!session.canRetypeLast)
        #expect(session.retypeLast() == false)
    }

    // MARK: Ending early

    @Test(arguments: [UInt64(1), 2, 3, 4])
    func endingEarlyReportsOnlyCompletedItems(seed: UInt64) throws {
        var session = makeSession(fillerEntries(4, stage: 5), seed: seed)
        var answered: [String: Int] = [:]
        var completed: [ItemResult] = []
        while completed.isEmpty || !answered.values.contains(1) {
            let question = try #require(session.current)
            let givenSubmission = session.submit(correctAnswer(for: question))
            let submission = try #require(givenSubmission)
            answered[question.itemID, default: 0] += 1
            if let result = submission.completed { completed.append(result) }
            session.advance()
        }
        session.end()

        #expect(session.phase == .finished)
        #expect(session.current == nil)
        #expect(session.lastOutcome == nil)
        #expect(session.results == completed)
        let partial = answered.filter { $0.value == 1 }.keys
        #expect(!partial.isEmpty)
        #expect(session.results.allSatisfy { !partial.contains($0.itemID) })

        #expect(session.submit(.text("Wort aa")) == nil)
        #expect(session.retypeLast() == false)
        session.advance()
        #expect(session.phase == .finished)
        #expect(session.results == completed)
    }

    @Test func endingInFeedbackAfterAWrongAnswerReportsNothing() throws {
        var session = makeSession(fillerEntries(3, stage: 1))
        let question = try #require(session.current)
        session.submit(wrongAnswer(for: question))
        session.end()
        #expect(session.results.isEmpty)
        #expect(!session.canRetypeLast)
    }

    // MARK: Results exactly once

    @Test(arguments: Array(UInt64(1)...25))
    func everyResultIsEmittedExactlyOnce(seed: UInt64) throws {
        let entries = Self.fillers.prefix(7).enumerated().map { entry($1, stage: $0 % 8 + 1) }
        var session = makeSession(entries, seed: seed, windowSize: 3)
        var answerRNG = SeededGenerator(seed: seed &+ 1000)
        var completed: [ItemResult] = []
        while let question = session.current {
            try #require(completed.count <= entries.count)
            let wrong = Int.random(in: 0..<3, using: &answerRNG) == 0
            let givenSubmission = session.submit(wrong ? wrongAnswer(for: question) : correctAnswer(for: question))
            let submission = try #require(givenSubmission)
            if let result = submission.completed { completed.append(result) }
            if session.canRetypeLast, Bool.random(using: &answerRNG), session.retypeLast() { continue }
            session.advance()
        }
        #expect(completed == session.results)
        #expect(completed.count == entries.count)
        #expect(Set(completed.map(\.itemID)).count == entries.count)
        #expect(session.progress == 1)
    }

    // MARK: Active window

    @Test(arguments: [UInt64(1), 2, 3, 4, 5, 6])
    func activeWindowNeverHoldsMoreThanWindowSizeItems(seed: UInt64) throws {
        var session = makeSession(fillerEntries(6, stage: 5), seed: seed, windowSize: 2)
        var open: Set<String> = []
        let misses = wrongOnceEach()
        while let question = session.current {
            open.insert(question.itemID)
            #expect(open.count <= 2)
            let givenSubmission = session.submit(misses(question) ? wrongAnswer(for: question) : correctAnswer(for: question))
            let submission = try #require(givenSubmission)
            if let result = submission.completed { open.remove(result.itemID) }
            session.advance()
        }
        #expect(session.results.count == 6)
    }

    @Test func windowOfOneFinishesEachItemBeforeTheNext() throws {
        var session = makeSession(fillerEntries(4, stage: 5), windowSize: 1)
        let run = try drive(&session)
        let order = run.presented.map(\.itemID)
        for pair in stride(from: 0, to: order.count, by: 2) {
            #expect(order[pair] == order[pair + 1])
        }
    }

    // MARK: Different-item preference

    @Test(arguments: [UInt64(1), 2, 3, 4, 5, 6, 7, 8])
    func sameItemIsNotAskedTwiceInARowWhileOthersArePending(seed: UInt64) throws {
        let entries = fillerEntries(4, stage: 5)
        var session = makeSession(entries, seed: seed)
        var previous: String?
        let misses = wrongOnceEach()
        while let question = session.current {
            if question.itemID == previous {
                #expect(session.results.count == entries.count - 1)
            }
            previous = question.itemID
            session.submit(misses(question) ? wrongAnswer(for: question) : correctAnswer(for: question))
            session.advance()
        }
        #expect(session.results.count == entries.count)
    }

    // MARK: Phases and progress

    @Test func submitOutsideAskingAndAdvanceWhileAskingChangeNothing() throws {
        var session = makeSession(fillerEntries(3, stage: 1))
        let question = try #require(session.current)
        session.advance()
        #expect(session.current == question)
        #expect(session.phase == .asking)

        session.submit(correctAnswer(for: question))
        let resultsAfterFirst = session.results
        #expect(session.submit(correctAnswer(for: question)) == nil)
        #expect(session.results == resultsAfterFirst)
        #expect(session.current == question)
    }

    @Test func progressCountsAnsweredFacets() throws {
        var session = makeSession([entry(Self.fillers[0], stage: 5), entry(Self.fillers[1], stage: 1)])
        #expect(session.totalItems == 2)
        let first = try #require(session.current)
        session.submit(wrongAnswer(for: first))
        #expect(session.progress == 0)
        session.advance()
        let second = try #require(session.current)
        session.submit(correctAnswer(for: second))
        #expect(abs(session.progress - 1.0 / 3.0) < 1e-9)
    }

    // MARK: "Letzte 10" (R5.12)

    /// Window of 3 over 8 items of two facets each, so words are begun and unseen.
    private func wrapUpSession(seed: UInt64) -> ReviewSession {
        makeSession(fillerEntries(8, stage: 3), seed: seed, windowSize: 3)
    }

    /// Wraps up at `step` answers, optionally in the feedback phase and after a wrong answer,
    /// and checks that exactly the begun items are finished.
    private func checkWrapUp(seed: UInt64, step: Int, inFeedback: Bool, wrong: Bool) throws {
        var session = wrapUpSession(seed: seed)
        var seen: Set<String> = []
        for _ in 0..<step {
            let question = try #require(session.current)
            seen.insert(question.itemID)
            session.submit(correctAnswer(for: question))
            session.advance()
        }
        let question = try #require(session.current)
        seen.insert(question.itemID)
        if inFeedback {
            session.submit(wrong ? wrongAnswer(for: question) : correctAnswer(for: question))
        }
        let waiting = session.waitingItems
        #expect(waiting > 0)
        let phase = session.phase
        let outcome = session.lastOutcome
        let done = session.results.count

        let left = session.wrapUp()

        #expect(session.totalItems == 8 - waiting)
        #expect(left == session.totalItems - session.results.count)
        #expect(session.results.count == done)
        #expect(session.waitingItems == 0)
        #expect(session.current == question)
        #expect(session.phase == phase)
        #expect(session.lastOutcome == outcome)
        let progress = session.progress
        let total = session.totalItems
        #expect(session.wrapUp() == left)
        #expect(session.totalItems == total && session.progress == progress)

        if inFeedback { session.advance() }
        var last = session.progress
        var guardCount = 0
        while let next = session.current {
            guardCount += 1
            try #require(guardCount < 100)
            seen.insert(next.itemID)
            session.submit(correctAnswer(for: next))
            #expect(session.progress >= last)
            last = session.progress
            session.advance()
        }
        #expect(session.phase == .finished)
        #expect(session.progress == 1)
        // Every begun item got all its facets; no dropped item was asked or reported.
        #expect(session.results.count == total)
        #expect(seen.isSubset(of: Set(session.results.map(\.itemID))))
        #expect(Set(session.results.map(\.itemID)).count == total)
    }

    @Test(arguments: [1, 2, 3, 4] as [UInt64], [0, 2, 5])
    func wrapUpWhileAsking(seed: UInt64, step: Int) throws {
        try checkWrapUp(seed: seed, step: step, inFeedback: false, wrong: false)
    }

    @Test(arguments: [1, 2, 3, 4] as [UInt64], [false, true])
    func wrapUpInFeedback(seed: UInt64, wrong: Bool) throws {
        for step in [0, 2, 5] {
            try checkWrapUp(seed: seed, step: step, inFeedback: true, wrong: wrong)
        }
    }

    @Test func wrapUpKeepsAtMostTheWindowOfTen() {
        var session = makeSession(fillerEntries(12, stage: 1))
        #expect(session.waitingItems == 2)
        #expect(session.wrapUp() == 10)
        #expect(session.totalItems == 10)
    }

    @Test func wrapUpWithNothingWaitingChangesNothing() {
        var session = makeSession(fillerEntries(9, stage: 3))
        #expect(session.waitingItems == 0)
        #expect(session.wrapUp() == 9)
        #expect(session.totalItems == 9)
        #expect(session.progress == 0)
    }

    @Test func wrapUpAfterTheEndReturnsZero() {
        var session = makeSession(fillerEntries(12, stage: 1))
        session.end()
        #expect(session.wrapUp() == 0)
        #expect(session.totalItems == 12)
    }

    @Test func emptySessionIsFinishedFromTheStart() {
        let empty = makeSession([])
        #expect(empty.phase == .finished)
        #expect(empty.current == nil)
        #expect(empty.totalItems == 0)
        #expect(empty.progress == 1)

        let onlyEmptyPlans = makeSession([entry(Self.fillers[0], stage: 5, plan: [])])
        #expect(onlyEmptyPlans.phase == .finished)
        #expect(onlyEmptyPlans.totalItems == 0)
        #expect(onlyEmptyPlans.results.isEmpty)
    }

    // MARK: Bundled level 1

    private func bundledSession(seed: UInt64) throws -> (ReviewSession, [ReviewEntry]) {
        let items = try bundledLevelOne()
        let entries = items.enumerated().map { entry($1, stage: $0 % 8 + 1) }
        return (makeSession(entries, unlocked: items, seed: seed), entries)
    }

    @Test(arguments: [UInt64(1), 2, 3])
    func bundledLevelOneAllCorrect(seed: UInt64) throws {
        var (session, entries) = try bundledSession(seed: seed)
        let run = try drive(&session)
        #expect(session.results.count == entries.count)
        #expect(session.results.allSatisfy { $0.incorrectAnswers == 0 })
        #expect(run.presented.count == entries.reduce(0) { $0 + $1.plan.count })
        #expect(run.presented.filter { $0.mode == .multipleChoice }.allSatisfy { $0.options.count == 4 })
    }

    @Test(arguments: [UInt64(1), 2, 3])
    func bundledLevelOneWrongOnceEach(seed: UInt64) throws {
        var (session, entries) = try bundledSession(seed: seed)
        let run = try drive(&session, answerWrong: wrongOnceEach())
        #expect(run.completed == session.results)
        #expect(session.results.count == entries.count)
        for entry in entries {
            let result = try #require(session.results.first { $0.itemID == entry.item.id })
            #expect(result.incorrectAnswers == entry.plan.count)
            #expect(result.stageBefore == entry.state.stage)
        }
    }

    // MARK: Listening questions (R25)

    private func listeningSession(_ entries: [ReviewEntry], unlocked: [ContentItem]? = nil, seed: UInt64) -> ReviewSession {
        ReviewSession(entries: entries, context: context(unlocked ?? Self.fillers, entries: entries), rng: SeededGenerator(seed: seed), listening: true)
    }

    /// The first question of many one-word sessions.
    private func firstQuestions(_ entry: ReviewEntry, unlocked: [ContentItem]? = nil) -> [Question] {
        (1...40).compactMap { listeningSession([entry], unlocked: unlocked, seed: $0).current }
    }

    @Test func aboutHalfOfTheMeaningQuestionsAreHeard() {
        let heard = firstQuestions(entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping])).filter { $0.isListening }.count
        #expect((10...30).contains(heard))
    }

    @Test func newWordsRecallAndTheDefaultAreNeverHeard() {
        #expect(!firstQuestions(entry(Self.fillers[0], stage: 2)).contains { $0.isListening })
        #expect(!firstQuestions(entry(Self.fillers[0], stage: 5, plan: [Self.recallTyping])).contains { $0.isListening })
        let off = (1...20).compactMap { makeSession([entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping])], seed: $0).current }
        #expect(!off.contains { $0.isListening })
    }

    @Test func soundAlikesAreNeverHeard() {
        let day = TestSupport.word("w.day", "낮", "Tag"), sickle = TestSupport.word("w.sickle", "낫", "Sichel")
        let questions = firstQuestions(entry(day, stage: 5, plan: [Self.meaningTyping]), unlocked: Self.fillers + [day, sickle])
        #expect(!questions.contains { $0.isListening })
    }

    @Test func aWrongAnswerShowsTheWordNextTime() throws {
        let one = entry(Self.fillers[0], stage: 5, plan: [Self.meaningTyping])
        let seed = try #require((1...40).first { listeningSession([one], seed: $0).current?.isListening == true })
        var session = listeningSession([one], seed: seed)
        session.submit(.text("Quatschwort"))
        session.advance()
        let again = try #require(session.current)
        #expect(again.itemID == one.item.id && !again.isListening)
        #expect(session.submit(correctAnswer(for: again))?.outcome == .correct)
    }
}
