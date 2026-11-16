import Testing
import Foundation
@testable import KoreanCore

@Suite struct DistractorPickerTests {
    private func options(
        _ target: ContentItem,
        in items: [ContentItem],
        stages: [String: Int] = [:],
        batch: Set<String> = [],
        seed: UInt64 = 1
    ) -> [ChoiceOption] {
        var rng = SeededGenerator(seed: seed)
        return DistractorPicker.options(
            for: target, unlockedItems: items, stages: stages, lessonBatch: batch, locale: "de", using: &rng
        )
    }

    private func started(_ items: [ContentItem], stage: Int = 2) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: items.map { ($0.id, stage) })
    }

    private let nouns = TestSupport.fillerWords(8, prefix: "n", wordClass: .noun)
    private let verbs = TestSupport.fillerWords(8, prefix: "v", wordClass: .verb).map {
        TestSupport.word($0.id, $0.korean, "Verb \($0.id)", wordClass: .verb)
    }

    @Test func returnsFourDistinctOptionsWithTheCorrectOneOnce() {
        let items = nouns
        for seed in 0..<30 {
            let result = options(items[0], in: items, stages: started(items), seed: UInt64(seed))
            #expect(result.count == 4)
            #expect(Set(result.map(\.itemID)).count == 4)
            #expect(Set(result.map(\.text)).count == 4)
            #expect(result.filter { $0.itemID == items[0].id }.count == 1)
        }
    }

    @Test func optionTextIsThePrimaryMeaning() throws {
        let items = nouns
        let result = options(items[0], in: items, stages: started(items))
        let correct = try #require(result.first { $0.itemID == items[0].id })
        #expect(correct.text == "Wort aa")
        for option in result {
            let item = try #require(items.first { $0.id == option.itemID })
            #expect(option.text == item.meaning(for: "de").primary)
        }
    }

    @Test func targetInUnlockedItemsIsNotOfferedTwice() {
        let items = nouns
        let result = options(items[0], in: items, stages: started(items))
        #expect(result.filter { $0.itemID == items[0].id }.count == 1)
    }

    @Test func onlyOffersItemsThatAreUnlocked() {
        let unlocked = Array(nouns[0..<5])
        let locked = Array(nouns[5..<8])
        let all = Set(unlocked.map(\.id))
        for seed in 0..<30 {
            let result = options(unlocked[0], in: unlocked, stages: started(unlocked + locked), seed: UInt64(seed))
            #expect(result.allSatisfy { all.contains($0.itemID) })
            #expect(!result.contains { id in locked.contains { $0.id == id.itemID } })
        }
    }

    @Test func neverOffersAnOverlappingMeaning() {
        let na = TestSupport.word("w.na", "나", "ich", accepted: ["ich", "ich (informell)"], wordClass: .pronoun)
        let jeo = TestSupport.word("w.jeo", "저", "ich", accepted: ["ich", "ich (höflich)"], wordClass: .pronoun)
        let others = TestSupport.fillerWords(4, prefix: "o", wordClass: .pronoun)
        let items = [na, jeo] + others
        for seed in 0..<50 {
            let forJeo = options(jeo, in: items, stages: started(items), seed: UInt64(seed))
            #expect(!forJeo.contains { $0.itemID == na.id })
            let forNa = options(na, in: items, stages: started(items), seed: UInt64(seed))
            #expect(!forNa.contains { $0.itemID == jeo.id })
            #expect(forNa.count == 4)
        }
    }

    @Test func overlapThroughAcceptedAnswersIsExcluded() {
        let target = TestSupport.word("w.a", "가", "Haus", accepted: ["Haus", "Heim"])
        let twin = TestSupport.word("w.b", "개", "Zuhause", accepted: ["Zuhause", "Heim"])
        let others = TestSupport.fillerWords(5, prefix: "o")
        let items = [target, twin] + others
        for seed in 0..<30 {
            let result = options(target, in: items, stages: started(items), seed: UInt64(seed))
            #expect(!result.contains { $0.itemID == twin.id })
        }
    }

    @Test func optionsNeverReadTheSame() {
        let target = TestSupport.word("w.t", "가", "Apfel")
        let sameA = TestSupport.word("w.s1", "개", "Der Hund", accepted: ["Der Hund"])
        let sameB = TestSupport.word("w.s2", "갸", "hund!", accepted: ["Hund2"])
        let others = TestSupport.fillerWords(5, prefix: "o")
        let items = [target, sameA, sameB] + others
        for seed in 0..<40 {
            let result = options(target, in: items, stages: started(items), seed: UInt64(seed))
            let normalized = result.map { GermanNormalizer.normalize($0.text) }
            #expect(Set(normalized).count == normalized.count)
        }
    }

    @Test func onlyOffersItemsOfTheTargetsKind() {
        let target = nouns[0]
        let phrases = TestSupport.fillerWords(5, prefix: "p").map {
            TestSupport.word($0.id, $0.korean, "Satz \($0.id)", kind: .phrase)
        }
        let items = Array(nouns[0..<3]) + phrases
        let result = options(target, in: items, stages: started(items))
        #expect(result.count == 3)
        #expect(result.allSatisfy { id in nouns.contains { $0.id == id.itemID } })
        let phraseResult = options(phrases[0], in: items, stages: started(items))
        #expect(phraseResult.count == 4)
        #expect(phraseResult.allSatisfy { id in phrases.contains { $0.id == id.itemID } })
    }

    @Test func prefersStartedItemsOfTheSameWordClass() {
        let target = nouns[0]
        let startedNouns = Array(nouns[1..<5])
        let items = [target] + startedNouns + Array(nouns[5..<8]) + verbs
        var stages = started(startedNouns)
        stages.merge(started(Array(verbs[0..<4])), uniquingKeysWith: { $1 })
        for seed in 0..<30 {
            let result = options(target, in: items, stages: stages, seed: UInt64(seed))
            let distractors = Set(result.map(\.itemID)).subtracting([target.id])
            #expect(distractors.isSubset(of: Set(startedNouns.map(\.id))))
            #expect(distractors.count == 3)
        }
    }

    @Test func lessonBatchItemsCountAsStarted() {
        let target = nouns[0]
        let batch = Set(nouns[1..<4].map(\.id))
        let items = [target] + nouns[1..<8]
        for seed in 0..<30 {
            let result = options(target, in: items, stages: [:], batch: batch, seed: UInt64(seed))
            #expect(Set(result.map(\.itemID)).subtracting([target.id]) == batch)
        }
    }

    @Test func fallsBackToOtherWordClassesWhenTheClassIsTooSmall() {
        let target = nouns[0]
        let startedNouns = Array(nouns[1..<3])
        let startedVerbs = Array(verbs[0..<4])
        let items = [target] + startedNouns + startedVerbs + nouns[3..<8]
        let stages = started(startedNouns + startedVerbs)
        var sawVerb = false
        for seed in 0..<30 {
            let result = options(target, in: items, stages: stages, seed: UInt64(seed))
            let ids = Set(result.map(\.itemID))
            #expect(startedNouns.allSatisfy { ids.contains($0.id) })
            #expect(result.count == 4)
            let extra = ids.subtracting([target.id] + startedNouns.map(\.id))
            #expect(extra.count == 1)
            #expect(extra.isSubset(of: Set(startedVerbs.map(\.id))))
            sawVerb = sawVerb || !extra.isEmpty
        }
        #expect(sawVerb)
    }

    @Test func fallsBackToNotYetStartedItemsLast() {
        let target = nouns[0]
        let startedNouns = [nouns[1]]
        let items = [target] + startedNouns + nouns[2..<8]
        let stages = started(startedNouns)
        for seed in 0..<30 {
            let result = options(target, in: items, stages: stages, seed: UInt64(seed))
            let ids = result.map(\.itemID)
            #expect(ids.count == 4)
            #expect(ids.contains(nouns[1].id))
        }
    }

    @Test func tierTwoIsExhaustedBeforeTierThree() {
        let target = nouns[0]
        let startedVerbs = Array(verbs[0..<3])
        let items = [target] + startedVerbs + nouns[1..<8]
        for seed in 0..<30 {
            let result = options(target, in: items, stages: started(startedVerbs), seed: UInt64(seed))
            #expect(Set(result.map(\.itemID)) == Set([target.id] + startedVerbs.map(\.id)))
        }
    }

    @Test func harvestedItemsCountAsStarted() {
        let target = nouns[0]
        let items = [target] + nouns[1..<8]
        let stages = started(Array(nouns[1..<4]), stage: 9)
        for seed in 0..<20 {
            let result = options(target, in: items, stages: stages, seed: UInt64(seed))
            #expect(Set(result.map(\.itemID)) == Set([target.id] + nouns[1..<4].map(\.id)))
        }
    }

    @Test func fewerOptionsWhenThePoolIsTooSmall() {
        let items = Array(nouns[0..<3])
        let result = options(items[0], in: items, stages: started(items))
        #expect(result.count == 3)
        #expect(options(items[0], in: [items[0]], stages: [:]).map(\.itemID) == [items[0].id])
        #expect(options(items[0], in: [], stages: [:]).map(\.itemID) == [items[0].id])
    }

    @Test func sameSeedGivesSameResultAndSeedsDiffer() {
        let items = nouns + verbs
        let stages = started(items)
        let first = options(items[0], in: items, stages: stages, seed: 42)
        #expect(first == options(items[0], in: items, stages: stages, seed: 42))
        let variants = Set((0..<20).map { options(items[0], in: items, stages: stages, seed: UInt64($0)).map(\.itemID) })
        #expect(variants.count > 1)
    }

    @Test func positionOfTheCorrectOptionVaries() {
        let items = nouns
        let stages = started(items)
        let positions = Set((0..<60).compactMap { seed in
            options(items[0], in: items, stages: stages, seed: UInt64(seed)).firstIndex { $0.itemID == items[0].id }
        })
        #expect(positions == [0, 1, 2, 3])
    }

    @Test func choiceWithinATierIsRandom() {
        let items = nouns
        let stages = started(items)
        let chosen = Set((0..<60).flatMap { seed in
            options(items[0], in: items, stages: stages, seed: UInt64(seed)).map(\.itemID)
        })
        #expect(chosen.count == items.count)
    }

    @Test func worksWithBundledContent() throws {
        let content = try TestSupport.bundledContent()
        let jeo = try TestSupport.bundledItem("저")
        let na = try TestSupport.bundledItem("나")
        let items = content.allItems
        for seed in 0..<30 {
            let result = options(jeo, in: items, stages: started(items), seed: UInt64(seed))
            #expect(!result.contains { $0.itemID == na.id })
            #expect(result.count == 4)
        }
    }
}
