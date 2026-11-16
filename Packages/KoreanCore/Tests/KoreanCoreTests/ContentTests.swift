import Foundation
import Testing
@testable import KoreanCore

@Suite struct ContentTests {
    private func manifest(locales: [String], defaultLocale: String) -> ContentManifest {
        ContentManifest(schemaVersion: 1, contentVersion: "0.0.1", defaultLocale: defaultLocale, locales: locales, levels: [])
    }

    private let twoLevels = TestSupport.content(levels: [
        [TestSupport.word("w.a", "가", "A"), TestSupport.word("w.b", "나", "B")],
        [TestSupport.word("w.c", "다", "C")],
    ])

    @Test func resolvesFirstSupportedLanguageByBase() {
        let m = manifest(locales: ["de", "en"], defaultLocale: "de")
        #expect(Content.resolveLocale(preferredLanguages: ["en-US", "de-DE"], manifest: m) == "en")
        let germanOnly = manifest(locales: ["de"], defaultLocale: "de")
        #expect(Content.resolveLocale(preferredLanguages: ["en-US", "de-DE"], manifest: germanOnly) == "de")
    }

    @Test func fallsBackToDefaultLocale() {
        let m = manifest(locales: ["de", "en"], defaultLocale: "en")
        #expect(Content.resolveLocale(preferredLanguages: ["fr"], manifest: m) == "en")
        #expect(Content.resolveLocale(preferredLanguages: [], manifest: m) == "en")
    }

    @Test func exactMatchWinsAndIgnoresCase() {
        let m = manifest(locales: ["de", "pt-BR"], defaultLocale: "de")
        #expect(Content.resolveLocale(preferredLanguages: ["pt-br"], manifest: m) == "pt-BR")
        #expect(Content.resolveLocale(preferredLanguages: ["de_AT"], manifest: m) == "de")
    }

    @Test func itemLookups() {
        #expect(twoLevels.item(id: "w.c")?.korean == "다")
        #expect(twoLevels.item(id: "w.zzz") == nil)
        #expect(twoLevels.contains(itemID: "w.a"))
        #expect(!twoLevels.contains(itemID: "w.zzz"))
    }

    @Test func levelLookups() {
        #expect(twoLevels.level(number: 2)?.items.count == 1)
        #expect(twoLevels.level(number: 3) == nil)
        #expect(twoLevels.levelNumbers == [1, 2])
        #expect(twoLevels.lastLevelNumber == 2)
        #expect(TestSupport.content(levels: []).lastLevelNumber == nil)
    }

    @Test func positionsAndLevelNumbers() {
        #expect(twoLevels.position(ofItem: "w.b") == Content.ItemPosition(level: 1, index: 1))
        #expect(twoLevels.position(ofItem: "w.c") == Content.ItemPosition(level: 2, index: 0))
        #expect(twoLevels.position(ofItem: "w.zzz") == nil)
        #expect(twoLevels.levelNumber(ofItem: "w.c") == 2)
        #expect(twoLevels.levelNumber(ofItem: "w.zzz") == nil)
    }

    @Test func positionsCompareByLevelThenIndex() {
        #expect(Content.ItemPosition(level: 1, index: 5) < Content.ItemPosition(level: 2, index: 0))
        #expect(Content.ItemPosition(level: 1, index: 1) < Content.ItemPosition(level: 1, index: 2))
    }

    @Test func allItemsFollowLevelThenFileOrder() {
        #expect(twoLevels.allItems.map(\.id) == ["w.a", "w.b", "w.c"])
    }

    @Test func levelsAreSortedEvenIfGivenOutOfOrder() {
        let l1 = Level(level: 1, title: ["de": "1"], items: [TestSupport.word("w.a", "가", "A")])
        let l2 = Level(level: 2, title: ["de": "2"], items: [TestSupport.word("w.b", "나", "B")])
        let m = manifest(locales: ["de"], defaultLocale: "de")
        let content = Content(manifest: m, levels: [l2, l1], locale: "de")
        #expect(content.levelNumbers == [1, 2])
        #expect(content.allItems.map(\.id) == ["w.a", "w.b"])
    }

    @Test func duplicateIDKeepsFirstPosition() {
        let content = TestSupport.content(levels: [
            [TestSupport.word("w.a", "가", "A")],
            [TestSupport.word("w.a", "나", "B")],
        ])
        #expect(content.levelNumber(ofItem: "w.a") == 1)
        #expect(content.item(id: "w.a")?.korean == "가")
    }

    @Test func meaningForLocale() {
        let item = ContentItem(id: "w.m", korean: "물", wordClass: .noun, meanings: [
            "de": LocalizedMeaning(primary: "Wasser", accepted: ["Wasser"]),
            "en": LocalizedMeaning(primary: "water", accepted: ["water"]),
        ])
        #expect(item.meaning(for: "en").primary == "water")
        #expect(item.meaning(for: "de").primary == "Wasser")
        #expect(item.meaning(for: "fr").primary == "Wasser")
    }

    @Test func meaningOfItemWithoutMeaningsIsEmpty() {
        let item = ContentItem(id: "w.m", korean: "물", wordClass: .noun, meanings: [:])
        #expect(item.meaning(for: "de").primary == "")
    }

    @Test func recallPromptUsesHintElsePrimary() {
        let plain = TestSupport.word("w.p", "물", "Wasser")
        let hinted = TestSupport.word("w.h", "저", "ich", recallHint: "ich (höflich)")
        #expect(plain.recallPrompt(for: "de") == "Wasser")
        #expect(hinted.recallPrompt(for: "de") == "ich (höflich)")
    }
}
