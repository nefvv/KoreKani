import Testing
import Foundation
@testable import KoreanCore

@Suite struct TileGeneratorTests {
    private func tiles(_ target: ContentItem, in items: [ContentItem], seed: UInt64 = 1) -> [Tile] {
        var rng = SeededGenerator(seed: seed)
        return TileGenerator.tiles(for: target, unlockedItems: items, using: &rng)
    }

    private func item(_ korean: String, _ id: String? = nil) -> ContentItem {
        TestSupport.word(id ?? "w.\(korean)", korean, "Bedeutung \(korean)")
    }

    /// Plenty of distinct syllables for distractors.
    private let pool = ["가나다라", "마바사아", "자차카타", "파하거너", "더러머버", "서어저처", "커터퍼허", "고노도로"].map {
        TestSupport.word("w.pool\($0)", $0, "Pool \($0)")
    }

    private func syllables(_ tiles: [Tile]) -> [Character] { tiles.map(\.syllable) }

    @Test(arguments: [("물", 4), ("우유", 5), ("안녕하", 6), ("안녕하세요", 8)])
    func totalFollowsTheCountRule(korean: String, expected: Int) {
        let target = item(korean)
        let result = tiles(target, in: [target] + pool)
        #expect(result.count == expected)
        #expect(result.count == max(4, korean.count + 3))
    }

    @Test func targetSyllablesAreIncludedWithMultiplicity() {
        let target = item("바나나")
        let result = tiles(target, in: [target] + pool)
        #expect(syllables(result).filter { $0 == "나" }.count == 2)
        #expect(syllables(result).filter { $0 == "바" }.count == 1)
        let nas = result.filter { $0.syllable == "나" }
        #expect(Set(nas.map(\.id)).count == 2)
    }

    @Test func spacesAreDroppedAndNotCounted() {
        let target = item("안녕 하세요")
        let result = tiles(target, in: [target] + pool)
        #expect(!result.contains { $0.syllable == " " })
        #expect(result.count == 5 + 3)
        for syllable in Hangul.syllables("안녕 하세요") {
            #expect(syllables(result).contains(syllable))
        }
    }

    @Test func distractorsAreNotInTheTargetAndDistinct() {
        let target = item("바나나")
        for seed in 0..<30 {
            let result = tiles(target, in: [target] + pool, seed: UInt64(seed))
            var remaining = syllables(result)
            for syllable in Hangul.syllables("바나나") {
                if let index = remaining.firstIndex(of: syllable) { remaining.remove(at: index) }
            }
            #expect(remaining.count == 3)
            #expect(Set(remaining).count == 3)
            #expect(!remaining.contains { Hangul.syllables("바나나").contains($0) })
        }
    }

    @Test func distractorsComeFromOtherItemsOnly() {
        let target = item("물")
        let other = item("우유")
        let result = tiles(target, in: [target, other])
        #expect(result.count == 3)
        #expect(Set(syllables(result)) == ["물", "우", "유"])
    }

    @Test func tileIdsAreUnique() {
        let target = item("바나나")
        let result = tiles(target, in: [target] + pool)
        #expect(Set(result.map(\.id)).count == result.count)
        #expect(Set(result.map(\.id)) == Set(0..<result.count))
    }

    @Test func similarSyllablesArePreferred() {
        // target 가: same initial ㄱ (거, 고), same medial ㅏ (나, 마); everything else is unrelated.
        let target = item("가")
        let similar = item("거나고마")
        let unrelated = item("두루미뜨쑤쭈")
        let allowed: Set<Character> = ["거", "나", "고", "마"]
        for seed in 0..<30 {
            let result = tiles(target, in: [target, similar, unrelated], seed: UInt64(seed))
            #expect(result.count == 4)
            let distractors = syllables(result).filter { $0 != "가" }
            #expect(distractors.allSatisfy { allowed.contains($0) })
            #expect(Set(distractors).count == 3)
        }
    }

    @Test func similarSyllablesAreRandomlyChosenAmongThePreferred() {
        let target = item("가")
        let similar = item("거나고마")
        let seen = Set((0..<40).flatMap { seed in
            syllables(tiles(target, in: [target, similar], seed: UInt64(seed)))
        })
        #expect(seen == ["가", "거", "나", "고", "마"])
    }

    @Test func fillsUpWithOtherSyllablesWhenTooFewSimilarExist() {
        let target = item("가")
        let similar = item("거")
        let unrelated = item("두루미")
        let result = tiles(target, in: [target, similar, unrelated])
        #expect(syllables(result).contains("거"))
        #expect(result.count == 4)
        #expect(Set(syllables(result)).subtracting(["가", "거"]).isSubset(of: ["두", "루", "미"]))
    }

    @Test func usesAllAvailableWhenTooFewExist() {
        let target = item("바나나")
        let result = tiles(target, in: [target, item("물")])
        #expect(result.count == 4)
        #expect(Set(syllables(result)) == ["바", "나", "물"])
        #expect(tiles(target, in: [target]).count == 3)
        #expect(tiles(target, in: []).count == 3)
    }

    @Test func sameSeedIsDeterministicAndSeedsDiffer() {
        let target = item("우유")
        let items = [target] + pool
        #expect(tiles(target, in: items, seed: 7) == tiles(target, in: items, seed: 7))
        let variants = Set((0..<20).map { tiles(target, in: items, seed: UInt64($0)).map(\.syllable).map(String.init).joined() })
        #expect(variants.count > 1)
    }

    @Test func answerOfTargetTilesInOrderIsTheKoreanFormWithoutSpaces() throws {
        for korean in ["바나나", "안녕 하세요", "물"] {
            let target = item(korean)
            let result = tiles(target, in: [target] + pool)
            var available = result
            var picked: [Tile] = []
            for syllable in Hangul.syllables(korean) {
                let index = try #require(available.firstIndex { $0.syllable == syllable })
                picked.append(available.remove(at: index))
            }
            #expect(TileGenerator.answer(from: picked) == korean.filter { $0 != " " })
        }
    }

    @Test func answerOfNoTilesIsEmpty() {
        #expect(TileGenerator.answer(from: []).isEmpty)
    }

    @Test func worksWithBundledContent() throws {
        let content = try TestSupport.bundledContent()
        let target = try TestSupport.bundledItem("아니요")
        let result = tiles(target, in: content.allItems)
        #expect(result.count == max(4, Hangul.syllables(target.korean).count + 3))
        #expect(Set(result.map(\.id)).count == result.count)
    }
}
