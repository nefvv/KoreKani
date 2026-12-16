import Testing
import Foundation
@testable import KoreanCore

@Suite struct ContentValidatorTests {
    // MARK: - Helpers

    private func issues(_ levels: [[ContentItem]]) -> [ContentIssue] {
        let content = TestSupport.content(levels: levels)
        return ContentValidator.validate(manifest: content.manifest, levels: content.levels)
    }

    private func issues(items: [ContentItem]) -> [ContentIssue] {
        issues([TestSupport.fillerWords(20) + items])
    }

    /// Fillers that share no id, Korean form or meaning with `fillerWords` of another range.
    private func fillers(_ count: Int, from start: Int) -> [ContentItem] {
        Array(TestSupport.fillerWords(start + count).dropFirst(start))
    }

    private func rules(_ issues: [ContentIssue]) -> Set<ContentValidator.Rule> {
        Set(issues.map(\.rule))
    }

    // MARK: - Valid content

    @Test func validLevelsPassAtBothBounds() {
        #expect(issues([TestSupport.fillerWords(20)]).isEmpty)
        #expect(issues([TestSupport.fillerWords(60)]).isEmpty)
    }

    @Test(arguments: [19, 61])
    func levelSizeOutOfRangeFailsV2(count: Int) {
        let found = issues([TestSupport.fillerWords(count)])
        #expect(found.map(\.rule) == [.v2])
        #expect(found.first?.level == 1)
    }

    @Test func bundledContentIsValid() {
        let found = ContentValidator.validate(baseURL: ContentLoader.bundledBaseURL)
        #expect(found.isEmpty, "\(found.map(\.description).joined(separator: "\n"))")
    }

    // MARK: - V1

    @Test func v1GapInLevelNumbers() {
        let content = TestSupport.content(levels: [TestSupport.fillerWords(20), fillers(20, from: 100)])
        let manifest = ContentManifest(
            schemaVersion: 1, contentVersion: "0.0.1", defaultLocale: "de", locales: ["de"],
            levels: [LevelRef(number: 1, file: "levels/level-01.json"), LevelRef(number: 3, file: "levels/level-03.json")]
        )
        let levels = [content.levels[0], Level(level: 3, title: ["de": "x"], items: content.levels[1].items)]
        #expect(rules(ContentValidator.validate(manifest: manifest, levels: levels)) == [.v1])
    }

    @Test func v1ListingOrderDoesNotMatter() {
        let content = TestSupport.content(levels: [TestSupport.fillerWords(20), fillers(20, from: 100)])
        let manifest = ContentManifest(
            schemaVersion: 1, contentVersion: "0.0.1", defaultLocale: "de", locales: ["de"],
            levels: Array(content.manifest.levels.reversed())
        )
        #expect(ContentValidator.validate(manifest: manifest, levels: content.levels.reversed()).isEmpty)
    }

    @Test func v1LevelNumberDiffersFromManifest() {
        let content = TestSupport.content(levels: [TestSupport.fillerWords(20)])
        let wrong = Level(level: 2, title: ["de": "x"], items: content.levels[0].items)
        let found = ContentValidator.validate(manifest: content.manifest, levels: [wrong])
        #expect(found.map(\.rule) == [.v1])
    }

    @Test func v1MissingManifest() throws {
        let base = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: base) }
        let found = ContentValidator.validate(baseURL: base)
        #expect(found.map(\.rule) == [.v1])
        #expect(found.first?.message.contains("manifest.json") == true)
    }

    @Test func v1UndecodableManifest() throws {
        let base = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: base) }
        try Data("{ nope".utf8).write(to: base.appendingPathComponent("manifest.json"))
        let found = ContentValidator.validate(baseURL: base)
        #expect(found.map(\.rule) == [.v1])
        #expect(found.first?.message.contains("manifest.json") == true)
    }

    @Test func v1MissingLevelFileStillChecksTheRest() throws {
        let content = TestSupport.content(levels: [TestSupport.fillerWords(20), fillers(19, from: 100)])
        let base = try TestSupport.writeContentFolder(manifest: content.manifest, levels: content.levels)
        defer { try? FileManager.default.removeItem(at: base) }
        try FileManager.default.removeItem(at: base.appendingPathComponent("levels/level-01.json"))
        let found = ContentValidator.validate(baseURL: base)
        #expect(found.map(\.rule) == [.v1, .v2])
        #expect(found.first?.message.contains("levels/level-01.json") == true)
    }

    @Test func v1UndecodableLevelFile() throws {
        let content = TestSupport.content(levels: [TestSupport.fillerWords(20)])
        let base = try TestSupport.writeContentFolder(manifest: content.manifest, levels: content.levels)
        defer { try? FileManager.default.removeItem(at: base) }
        try Data("[]".utf8).write(to: base.appendingPathComponent("levels/level-01.json"))
        let found = ContentValidator.validate(baseURL: base)
        #expect(found.map(\.rule) == [.v1])
        #expect(found.first?.message.contains("levels/level-01.json") == true)
    }

    @Test func validFolderPasses() throws {
        let content = TestSupport.content(levels: [TestSupport.fillerWords(20)])
        let base = try TestSupport.writeContentFolder(manifest: content.manifest, levels: content.levels)
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(ContentValidator.validate(baseURL: base).isEmpty)
    }

    // MARK: - V3

    @Test func v3DuplicateIDAcrossLevels() {
        let first = TestSupport.fillerWords(20)
        let second = fillers(20, from: 100)
        let clash = TestSupport.word(first[0].id, "집", "Haus")
        let found = issues([first, [clash] + second.dropFirst()])
        #expect(found.map(\.rule) == [.v3])
        #expect(found.first?.level == 2)
        #expect(found.first?.itemID == first[0].id)
    }

    @Test(arguments: ["mul", "w.Mul", "w.mul_2", "w.mul-", "w.1", "w.mul-x", "w.müll", "x.mul"])
    func v3BadIDFormat(id: String) {
        let found = issues(items: [TestSupport.word(id, "집", "Haus")])
        #expect(found.map(\.rule) == [.v3])
        #expect(found.first?.itemID == id)
    }

    @Test(arguments: ["w.mul", "w.mul-2", "w.mul-12"])
    func v3GoodIDFormat(id: String) {
        #expect(issues(items: [TestSupport.word(id, "집", "Haus")]).isEmpty)
    }

    // MARK: - V4

    @Test(arguments: ["water", "물1", "ㅁㅜㄹ", "", "물\u{200B}", "\u{1105}\u{116E}\u{11AF}"])
    func v4BadKorean(korean: String) {
        let found = issues(items: [TestSupport.word("w.bad", korean, "Haus")])
        #expect(found.map(\.rule) == [.v4])
    }

    @Test func v4BadAcceptedKorean() {
        let found = issues(items: [TestSupport.word("w.bad", "집", "Haus", acceptedKorean: ["jip"])])
        #expect(found.map(\.rule) == [.v4])
    }

    @Test func v4SpacesAreAllowed() {
        #expect(issues(items: [TestSupport.word("w.bad", "안녕 하세요", "Haus", acceptedKorean: ["안녕하세요"])]).isEmpty)
    }

    // MARK: - V5

    @Test func v5MissingLocale() {
        let content = TestSupport.content(levels: [TestSupport.fillerWords(20)])
        let manifest = ContentManifest(
            schemaVersion: 1, contentVersion: "0.0.1", defaultLocale: "de", locales: ["de", "en"],
            levels: content.manifest.levels
        )
        let found = ContentValidator.validate(manifest: manifest, levels: content.levels)
        #expect(rules(found) == [.v5])
        #expect(found.count == 20)
    }

    // MARK: - V6

    @Test func v6EmptyPrimary() {
        let found = issues(items: [TestSupport.word("w.bad", "집", "  ", accepted: ["Haus"])])
        #expect(found.map(\.rule) == [.v6])
    }

    @Test func v6EmptyAccepted() {
        let found = issues(items: [TestSupport.word("w.bad", "집", "Haus", accepted: [])])
        #expect(found.map(\.rule) == [.v6])
    }

    @Test func v6DuplicateAfterNormalization() {
        let found = issues(items: [TestSupport.word("w.bad", "집", "Haus", accepted: ["Haus", "das haus", "Hause"])])
        #expect(found.map(\.rule) == [.v6])
        #expect(found.count == 1)
    }

    @Test func v6ParenthesesAreNotExpandedForDuplicates() {
        let found = issues(items: [TestSupport.word("w.ok", "집", "Haus", accepted: ["Haus", "Haus (klein)"])])
        #expect(found.isEmpty)
    }

    // MARK: - V7

    @Test func v7OverlapWithoutHintsFails() {
        let found = issues(items: [
            TestSupport.word("w.ja", "저", "ich (a)", accepted: ["ich (a)"]),
            TestSupport.word("w.jb", "나", "ich (b)", accepted: ["ich (b)"]),
        ])
        #expect(found.map(\.rule) == [.v7, .v7])
        #expect(found.map(\.itemID) == ["w.ja", "w.jb"])
    }

    @Test func v7OverlapWithDifferentHintsPasses() {
        let found = issues(items: [
            TestSupport.word("w.ja", "저", "ich (a)", recallHint: "ich (höflich)"),
            TestSupport.word("w.jb", "나", "ich (b)", recallHint: "ich (informell)"),
        ])
        #expect(found.isEmpty)
    }

    @Test func v7OverlapWithIdenticalHintsFails() {
        let found = issues(items: [
            TestSupport.word("w.ja", "저", "ich (a)", recallHint: "ich"),
            TestSupport.word("w.jb", "나", "ich (b)", recallHint: "ich"),
        ])
        #expect(found.map(\.rule) == [.v7, .v7])
    }

    @Test func v7OneHintMissingReportsOnlyThatItem() {
        let found = issues(items: [
            TestSupport.word("w.ja", "저", "ich (a)", recallHint: "ich (höflich)"),
            TestSupport.word("w.jb", "나", "ich (b)"),
        ])
        #expect(found.map(\.itemID) == ["w.jb"])
    }

    @Test func v7ChecksAcrossLevels() {
        let found = issues([
            TestSupport.fillerWords(19) + [TestSupport.word("w.ja", "저", "ich")],
            fillers(19, from: 100) + [TestSupport.word("w.jb", "나", "ich")],
        ])
        #expect(rules(found) == [.v7])
        #expect(found.map(\.level) == [1, 2])
    }

    // MARK: - V8

    @Test func v8RejectedIsOwnMeaningKey() {
        let found = issues(items: [TestSupport.word("w.bad", "집", "Haus", accepted: ["Haus", "Heim"], rejected: ["das Heim"])])
        #expect(found.map(\.rule) == [.v8])
    }

    @Test func v8UnrelatedRejectedPasses() {
        #expect(issues(items: [TestSupport.word("w.ok", "집", "Haus", rejected: ["Hut"])]).isEmpty)
    }

    // MARK: - V9

    @Test func v9ExampleWithoutTranslation() {
        let broken = Example(ko: "집이에요", translation: ["en": "It is a house."])
        let found = issues(items: [TestSupport.word("w.bad", "집", "Haus", examples: [broken])])
        #expect(found.map(\.rule) == [.v9])
    }

    @Test func v9ExampleWithTranslationPasses() {
        let fine = Example(ko: "집이에요", translation: ["de": "Es ist ein Haus."])
        #expect(issues(items: [TestSupport.word("w.ok", "집", "Haus", examples: [fine])]).isEmpty)
    }

    // MARK: - V10

    @Test(arguments: [ItemKind.grammar, .phrase])
    func v10NonWordKind(kind: ItemKind) {
        let found = issues(items: [TestSupport.word("w.bad", "집", "Haus", kind: kind)])
        #expect(found.map(\.rule) == [.v10])
    }

    @Test func v10NonEmptyRequires() {
        let found = issues(items: [TestSupport.word("w.bad", "집", "Haus", requires: ["w.other"])])
        #expect(found.map(\.rule) == [.v10])
    }

    @Test func v10EmptyRequiresPasses() {
        #expect(issues(items: [TestSupport.word("w.ok", "집", "Haus", requires: [])]).isEmpty)
    }

    // MARK: - V11

    @Test func v11SameKoreanWithoutSuffixFails() {
        let found = issues(items: [
            TestSupport.word("w.eye", "눈", "Auge"),
            TestSupport.word("w.snow", "눈", "Schnee"),
        ])
        #expect(found.map(\.rule) == [.v11])
        #expect(found.first?.itemID == "w.snow")
    }

    @Test func v11HomonymsWithSuffixPass() {
        let found = issues(items: [
            TestSupport.word("w.eye", "눈", "Auge"),
            TestSupport.word("w.eye-2", "눈", "Schnee"),
            TestSupport.word("w.eye-3", "눈", "Knospe"),
        ])
        #expect(found.isEmpty)
    }

    @Test func v11ComparesAfterKoreanNormalization() {
        let found = issues(items: [
            TestSupport.word("w.hello", "안녕 하세요", "Hallo"),
            TestSupport.word("w.hi", "안녕하세요", "Guten Tag"),
        ])
        #expect(found.map(\.rule) == [.v11])
    }

    // MARK: - Reporting

    @Test func issuesAreOrderedByRuleThenLevelThenPosition() {
        let found = issues([
            TestSupport.fillerWords(19) + [TestSupport.word("w.badone", "x", "Haus")],
            fillers(19, from: 100) + [TestSupport.word("w.badtwo", "y", "Haus")],
            fillers(3, from: 200),
        ])
        #expect(found.map(\.rule) == [.v2, .v4, .v4, .v7, .v7])
        #expect(found.compactMap(\.itemID).filter { $0.hasPrefix("w.bad") } == ["w.badone", "w.badtwo", "w.badone", "w.badtwo"])
        #expect(found.first?.level == 3)
    }

    @Test func issueDescriptionNamesRuleLevelAndItem() {
        let issue = ContentIssue(rule: .v4, message: "bad", level: 2, itemID: "w.x")
        #expect(issue.description == "V4 · level 2 · w.x: bad")
    }
}
