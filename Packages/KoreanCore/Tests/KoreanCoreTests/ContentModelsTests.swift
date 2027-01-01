import Foundation
import Testing
@testable import KoreanCore

@Suite struct ContentModelsTests {
    private func bundledLevel1() throws -> Level {
        let url = ContentLoader.bundledBaseURL.appendingPathComponent("levels/level-01.json")
        return try JSONDecoder().decode(Level.self, from: Data(contentsOf: url))
    }

    private func decodeItem(_ json: String) throws -> ContentItem {
        try JSONDecoder().decode(ContentItem.self, from: Data(json.utf8))
    }

    private func itemJSON(kind: String = "word", wordClass: String = "noun") -> String {
        """
        {"id":"w.x","kind":"\(kind)","korean":"엑","wordClass":"\(wordClass)",
         "meanings":{"de":{"primary":"x","accepted":["x"]}}}
        """
    }

    @Test func level1DecodesWithThirtyItems() throws {
        let level = try bundledLevel1()
        #expect(level.level == 1)
        #expect(level.items.count == 30)
        #expect(!level.title(for: "de").isEmpty)
    }

    @Test func missingOptionalFieldsDecodeAsNil() throws {
        let item = try TestSupport.bundledItem("물")
        #expect(item.acceptedKorean == nil)
        #expect(item.requires == nil)
        #expect(item.meaning(for: "de").rejected == nil)
    }

    @Test func acceptedKoreanIsReadForAniyo() throws {
        let item = try TestSupport.bundledItem("아니요")
        #expect(item.acceptedKorean == ["아뇨"])
        #expect(item.meaning(for: "de").primary == "nein")
    }

    @Test func rejectedIsReadForMilk() throws {
        let item = try TestSupport.bundledItem("우유")
        #expect(item.meaning(for: "de").primary == "Milch")
        #expect(item.meaning(for: "de").rejected == ["mich"])
    }

    @Test func recallHintIsReadForJeo() throws {
        let item = try TestSupport.bundledItem("저")
        #expect(item.wordClass == .pronoun)
        #expect(item.meaning(for: "de").recallHint == "ich (höflich)")
    }

    @Test func examplesWithAndWithoutLiteral() throws {
        let hello = try TestSupport.bundledItem("안녕하세요")
        let helloExample = try #require(hello.examples?.first)
        #expect(helloExample.literal == nil)
        #expect(helloExample.translation["de"] == "Hallo! Ich bin Minsu von nebenan.")

        let thanks = try TestSupport.bundledItem("감사합니다")
        let thanksExample = try #require(thanks.examples?.first)
        #expect(thanksExample.literal?["de"] == "Geschenk danke-(höflich)! wirklich hübsch-(höflich)")
    }

    @Test func kindDefaultsAreDecodedFromJSON() throws {
        let item = try decodeItem(itemJSON())
        #expect(item.kind == .word)
        #expect(item.wordClass == .noun)
    }

    @Test func itemRoundTripsThroughJSON() throws {
        let item = ContentItem(
            id: "w.rt",
            kind: .phrase,
            korean: "아니요",
            acceptedKorean: ["아뇨"],
            wordClass: .expression,
            meanings: ["de": LocalizedMeaning(primary: "nein", accepted: ["nein"], rejected: ["nie"], recallHint: "Nein!", note: "kurz")],
            examples: [Example(ko: "아니요", translation: ["de": "Nein"], literal: ["de": "nein"])],
            requires: ["w.a"],
            tags: ["basics"]
        )
        let data = try JSONEncoder().encode(item)
        #expect(try JSONDecoder().decode(ContentItem.self, from: data) == item)
    }

    @Test func minimalItemRoundTrips() throws {
        let item = TestSupport.word("w.min", "물", "Wasser")
        let data = try JSONEncoder().encode(item)
        #expect(try JSONDecoder().decode(ContentItem.self, from: data) == item)
    }

    @Test func manifestRoundTrips() throws {
        let manifest = ContentManifest(
            schemaVersion: 1, contentVersion: "0.1.0", defaultLocale: "de", locales: ["de", "en"],
            levels: [LevelRef(number: 1, file: "levels/level-01.json")]
        )
        let data = try JSONEncoder().encode(manifest)
        #expect(try JSONDecoder().decode(ContentManifest.self, from: data) == manifest)
    }

    @Test func unknownWordClassFailsToDecode() {
        #expect(throws: DecodingError.self) { try decodeItem(itemJSON(wordClass: "gerund")) }
    }

    @Test func unknownKindFailsToDecode() {
        #expect(throws: DecodingError.self) { try decodeItem(itemJSON(kind: "idiom")) }
    }

    @Test(arguments: ["word", "grammar", "phrase"])
    func everyKindDecodes(kind: String) throws {
        #expect(try decodeItem(itemJSON(kind: kind)).kind.rawValue == kind)
    }

    @Test(arguments: WordClass.allCases)
    func everyWordClassDecodes(wordClass: WordClass) throws {
        #expect(try decodeItem(itemJSON(wordClass: wordClass.rawValue)).wordClass == wordClass)
    }

    @Test func levelTitleFallsBackToAnyLocale() {
        let level = Level(level: 1, title: ["de": "Erste Wörter"], items: [])
        #expect(level.title(for: "de") == "Erste Wörter")
        #expect(level.title(for: "en") == "Erste Wörter")
        #expect(Level(level: 1, title: [:], items: []).title(for: "de") == "")
    }
}
