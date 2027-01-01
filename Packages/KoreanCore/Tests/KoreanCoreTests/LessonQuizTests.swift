import Testing
import Foundation
@testable import KoreanCore

@Suite struct LessonQuizTests {
    private static let batch = TestSupport.fillerWords(4, prefix: "lsn")
    private static let others = TestSupport.fillerWords(6, prefix: "old", wordClass: .verb)
    private static let context = QuizContext(
        locale: "de",
        unlockedItems: batch + others,
        stages: Dictionary(uniqueKeysWithValues: others.map { ($0.id, 3) })
    )

    private func makeQuiz(items: [ContentItem] = batch, context: QuizContext = context, seed: UInt64 = 1) -> LessonQuiz {
        LessonQuiz(items: items, context: context, rng: SeededGenerator(seed: seed))
    }

    private func wrongChoice(for question: Question) throws -> Answer {
        let option = try #require(question.options.first { $0.itemID != question.itemID })
        return .choice(itemID: option.itemID)
    }

    @Test func asksEveryItemOnceInLessonOrderAsMeaningMultipleChoice() throws {
        var quiz = makeQuiz()
        var asked: [String] = []
        while let question = quiz.current {
            #expect(question.facet == .meaning)
            #expect(question.mode == .multipleChoice)
            #expect(question.prompt == question.item.korean)
            #expect(question.options.contains { $0.itemID == question.itemID })
            asked.append(question.itemID)
            let givenSubmission = quiz.submit(.choice(itemID: question.itemID))
            let submission = try #require(givenSubmission)
            #expect(submission.outcome == .correct)
            #expect(submission.passedItemID == question.itemID)
            #expect(quiz.phase == .feedback)
            quiz.advance()
        }
        #expect(asked == Self.batch.map(\.id))
        #expect(quiz.phase == .finished)
        #expect(quiz.passedItemIDs == Self.batch.map(\.id))
        #expect(quiz.progress == 1)
    }

    @Test func wrongAnswerMovesTheQuestionToTheEnd() throws {
        var quiz = makeQuiz()
        let first = try #require(quiz.current)
        let givenSubmission = quiz.submit(try wrongChoice(for: first))
        let submission = try #require(givenSubmission)
        #expect(submission.outcome == .wrong(diff: nil))
        #expect(submission.passedItemID == nil)
        #expect(quiz.lastOutcome == .wrong(diff: nil))
        #expect(quiz.passedItemIDs.isEmpty)
        quiz.advance()

        var asked: [String] = []
        while let question = quiz.current {
            asked.append(question.itemID)
            quiz.submit(.choice(itemID: question.itemID))
            quiz.advance()
        }
        let ids = Self.batch.map(\.id)
        #expect(asked == Array(ids.dropFirst()) + [ids[0]])
        #expect(quiz.passedItemIDs == Array(ids.dropFirst()) + [ids[0]])
    }

    @Test func requeuedQuestionGetsANewID() throws {
        var quiz = makeQuiz(items: [Self.batch[0]])
        let first = try #require(quiz.current)
        quiz.submit(try wrongChoice(for: first))
        quiz.advance()
        let again = try #require(quiz.current)
        #expect(again.itemID == first.itemID)
        #expect(again.id != first.id)
    }

    @Test func textAnswerIsWrong() throws {
        var quiz = makeQuiz()
        let givenSubmission = quiz.submit(.text(Self.batch[0].meaning(for: "de").primary))
        let submission = try #require(givenSubmission)
        #expect(submission.outcome == .wrong(diff: nil))
    }

    @Test func endingEarlyKeepsOnlyPassedItems() throws {
        var quiz = makeQuiz()
        let first = try #require(quiz.current)
        quiz.submit(.choice(itemID: first.itemID))
        quiz.advance()
        let second = try #require(quiz.current)
        quiz.submit(try wrongChoice(for: second))
        quiz.end()
        #expect(quiz.phase == .finished)
        #expect(quiz.current == nil)
        #expect(quiz.lastOutcome == nil)
        #expect(quiz.passedItemIDs == [first.itemID])
        #expect(quiz.submit(.choice(itemID: second.itemID)) == nil)
        quiz.advance()
        #expect(quiz.phase == .finished)
    }

    @Test func progressCountsPassedItems() throws {
        var quiz = makeQuiz()
        #expect(quiz.totalItems == 4)
        #expect(quiz.progress == 0)
        let first = try #require(quiz.current)
        quiz.submit(try wrongChoice(for: first))
        #expect(quiz.progress == 0)
        quiz.advance()
        let second = try #require(quiz.current)
        quiz.submit(.choice(itemID: second.itemID))
        #expect(quiz.progress == 0.25)
    }

    @Test func submitOutsideAskingChangesNothing() throws {
        var quiz = makeQuiz()
        let first = try #require(quiz.current)
        quiz.submit(.choice(itemID: first.itemID))
        #expect(quiz.submit(.choice(itemID: first.itemID)) == nil)
        #expect(quiz.passedItemIDs == [first.itemID])
        #expect(quiz.current == first)
    }

    @Test func advanceWhileAskingDoesNothing() throws {
        var quiz = makeQuiz()
        let first = try #require(quiz.current)
        quiz.advance()
        #expect(quiz.current == first)
        #expect(quiz.phase == .asking)
        #expect(quiz.lastOutcome == nil)
    }

    @Test func emptyQuizIsFinishedFromTheStart() {
        let quiz = makeQuiz(items: [])
        #expect(quiz.phase == .finished)
        #expect(quiz.current == nil)
        #expect(quiz.totalItems == 0)
        #expect(quiz.progress == 1)
    }

    @Test(arguments: [UInt64(1), 2, 3, 4, 5, 6, 7, 8])
    func distractorsComeOnlyFromUnlockedItems(seed: UInt64) throws {
        let unlockedOthers = Array(Self.others.prefix(4))
        let context = QuizContext(locale: "de", unlockedItems: unlockedOthers, stages: [:])
        var quiz = makeQuiz(context: context, seed: seed)
        let unlocked = Set(unlockedOthers.map(\.id))
        while let question = quiz.current {
            let distractors = question.options.filter { $0.itemID != question.itemID }
            #expect(distractors.count == 3)
            #expect(distractors.allSatisfy { unlocked.contains($0.itemID) })
            quiz.submit(.choice(itemID: question.itemID))
            quiz.advance()
        }
    }

    @Test func batchItemsServeAsDistractorsWhenNothingElseIsStarted() throws {
        let context = QuizContext(locale: "de", unlockedItems: Self.batch, stages: [:])
        let quiz = makeQuiz(context: context)
        let question = try #require(quiz.current)
        #expect(Set(question.options.map(\.itemID)) == Set(Self.batch.map(\.id)))
    }

    @Test func sameSeedGivesTheSameQuestions() {
        let a = makeQuiz(seed: 42)
        let b = makeQuiz(seed: 42)
        #expect(a.current == b.current)
    }

    @Test func bundledLevelOneLessonRunsToCompletion() throws {
        let content = try TestSupport.bundledContent()
        let levelOne = try #require(content.level(number: 1)).items
        let context = QuizContext(locale: content.locale, unlockedItems: levelOne, stages: [:])
        var quiz = LessonQuiz(items: Array(levelOne.prefix(5)), context: context, rng: SeededGenerator(seed: 9))
        var wrongOnce: Set<String> = []
        while let question = quiz.current {
            #expect(question.options.count == 4)
            if wrongOnce.insert(question.itemID).inserted {
                quiz.submit(try wrongChoice(for: question))
            } else {
                quiz.submit(.choice(itemID: question.itemID))
            }
            quiz.advance()
        }
        #expect(quiz.passedItemIDs == levelOne.prefix(5).map(\.id))
    }

    // MARK: - Typed ("Immer schreiben", R10.6)

    private func typedQuiz(synonyms: [String: [String]] = [:]) -> LessonQuiz {
        LessonQuiz(items: Self.batch, context: Self.context, rng: SeededGenerator(seed: 1), typed: true, userSynonyms: synonyms)
    }

    @Test func typedQuizAsksWithoutOptionsAndChecksText() throws {
        var quiz = typedQuiz()
        while let question = quiz.current {
            #expect(question.mode == .typingGerman)
            #expect(question.options.isEmpty)
            let result = quiz.submit(.text(question.item.meaning(for: "de").primary))
            #expect(result?.passedItemID == question.itemID)
            quiz.advance()
        }
        #expect(quiz.passedItemIDs == Self.batch.map(\.id))
    }

    @Test func typedHangulIsARetry() throws {
        var quiz = typedQuiz()
        let first = try #require(quiz.current)
        #expect(quiz.submit(.text("한국"))?.outcome == .wrongScript)
        #expect(quiz.phase == .asking)
        #expect(quiz.current == first)
    }

    @Test func typedAnswerAcceptsOwnSynonyms() throws {
        let id = Self.batch[0].id
        var quiz = typedQuiz(synonyms: [id: ["Eigenwort"]])
        #expect(quiz.submit(.text("eigenwort"))?.passedItemID == id)
    }

    @Test func retypingAsksTheSameQuestionAgain() throws {
        var quiz = typedQuiz()
        let first = try #require(quiz.current)
        #expect(!quiz.canRetypeLast)
        for _ in 0..<2 {
            quiz.submit(.text("ganz falsch"))
            #expect(quiz.canRetypeLast)
            #expect(quiz.retypeLast() == true)
            #expect(quiz.phase == .asking)
            #expect(quiz.lastOutcome == nil)
            #expect(quiz.current == first)
        }
        #expect(quiz.retypeLast() == false)
        var asked: [String] = []
        while let question = quiz.current {
            asked.append(question.itemID)
            quiz.submit(.text(question.item.meaning(for: "de").primary))
            quiz.advance()
        }
        #expect(asked == Self.batch.map(\.id))
    }

    @Test func aNewSynonymPassesTheWrongAnswerOnce() throws {
        var quiz = typedQuiz()
        let first = try #require(quiz.current)
        quiz.submit(.text("Eigenwort"))
        #expect(quiz.addSynonym("Eigenwort")?.passedItemID == first.itemID)
        #expect(quiz.lastOutcome == .correct)
        #expect(!quiz.canRetypeLast)
        quiz.advance()
        #expect(quiz.current?.itemID != first.itemID)
        #expect(quiz.passedItemIDs == [first.itemID])
    }

    @Test func anotherSynonymOnlyCountsFromTheNextAnswer() throws {
        var quiz = typedQuiz()
        quiz.submit(.text("ganz falsch"))
        #expect(quiz.addSynonym("Eigenwort") == nil)
        #expect(quiz.lastOutcome == .wrong(diff: nil))
        #expect(quiz.retypeLast() == true)
        #expect(quiz.submit(.text("Eigenwort"))?.outcome == .correct)
    }

    @Test func multipleChoiceCannotBeRetyped() throws {
        var quiz = makeQuiz()
        quiz.submit(try wrongChoice(for: try #require(quiz.current)))
        #expect(!quiz.canRetypeLast)
        #expect(quiz.retypeLast() == false)
    }
}
