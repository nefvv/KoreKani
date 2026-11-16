import Foundation
import Testing
@testable import KoreanCore

@Suite struct ContentLoaderTests {
    private func manifest(_ refs: [LevelRef], locales: [String] = ["de"], defaultLocale: String = "de") -> ContentManifest {
        ContentManifest(schemaVersion: 1, contentVersion: "0.0.1", defaultLocale: defaultLocale, locales: locales, levels: refs)
    }

    private func ref(_ number: Int) -> LevelRef {
        LevelRef(number: number, file: "levels/level-0\(number).json")
    }

    private func level(_ number: Int, _ items: [ContentItem]) -> Level {
        Level(level: number, title: ["de": "Level \(number)"], items: items)
    }

    @discardableResult
    private func withFolder<T>(manifest: ContentManifest, levels: [Level], _ body: (URL) throws -> T) throws -> T {
        let base = try TestSupport.writeContentFolder(manifest: manifest, levels: levels)
        defer { try? FileManager.default.removeItem(at: base) }
        return try body(base)
    }

    @Test func loadsFixtureFolder() throws {
        let a = TestSupport.word("w.a", "가", "A")
        let b = TestSupport.word("w.b", "나", "B")
        let content = try withFolder(manifest: manifest([ref(1), ref(2)]), levels: [level(1, [a]), level(2, [b])]) {
            try ContentLoader.load(baseURL: $0, preferredLanguages: ["de-DE"])
        }
        #expect(content.locale == "de")
        #expect(content.levelNumbers == [1, 2])
        #expect(content.allItems == [a, b])
        #expect(content.manifest.contentVersion == "0.0.1")
    }

    @Test func levelsListedOutOfOrderAreSorted() throws {
        let content = try withFolder(
            manifest: manifest([ref(2), ref(1)]),
            levels: [level(2, [TestSupport.word("w.b", "나", "B")]), level(1, [TestSupport.word("w.a", "가", "A")])]
        ) { try ContentLoader.load(baseURL: $0, preferredLanguages: ["de"]) }
        #expect(content.allItems.map(\.id) == ["w.a", "w.b"])
    }

    @Test func resolvesLocaleFromPreferredLanguages() throws {
        let item = ContentItem(id: "w.a", korean: "가", wordClass: .noun, meanings: [
            "de": LocalizedMeaning(primary: "A", accepted: ["A"]),
            "en": LocalizedMeaning(primary: "a", accepted: ["a"]),
        ])
        try withFolder(manifest: manifest([ref(1)], locales: ["de", "en"]), levels: [level(1, [item])]) { base in
            let english = try ContentLoader.load(baseURL: base, preferredLanguages: ["en-US", "de-DE"])
            let fallback = try ContentLoader.load(baseURL: base, preferredLanguages: ["fr"])
            #expect(english.locale == "en")
            #expect(fallback.locale == "de")
        }
    }

    @Test func missingManifestReportsRelativePath() throws {
        let base = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(throws: ContentError.fileMissing(path: "manifest.json")) {
            try ContentLoader.load(baseURL: base, preferredLanguages: ["de"])
        }
    }

    @Test func missingLevelFileReportsRelativePath() throws {
        let base = try TestSupport.writeContentFolder(
            manifest: manifest([ref(1), ref(2)]), levels: [level(1, [TestSupport.word("w.a", "가", "A")])]
        )
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(throws: ContentError.fileMissing(path: "levels/level-02.json")) {
            try ContentLoader.load(baseURL: base, preferredLanguages: ["de"])
        }
    }

    @Test func badLevelJSONReportsInvalidJSON() throws {
        let base = try TestSupport.writeContentFolder(
            manifest: manifest([ref(1)]), levels: [level(1, [TestSupport.word("w.a", "가", "A")])]
        )
        defer { try? FileManager.default.removeItem(at: base) }
        try Data("{ not json".utf8).write(to: base.appendingPathComponent("levels/level-01.json"))
        do {
            _ = try ContentLoader.load(baseURL: base, preferredLanguages: ["de"])
            Issue.record("expected an error")
        } catch let ContentError.invalidJSON(path, reason) {
            #expect(path == "levels/level-01.json")
            #expect(!reason.isEmpty)
        }
    }

    @Test func badManifestJSONReportsInvalidJSON() throws {
        let base = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: base) }
        try Data("[]".utf8).write(to: base.appendingPathComponent("manifest.json"))
        do {
            _ = try ContentLoader.load(baseURL: base, preferredLanguages: ["de"])
            Issue.record("expected an error")
        } catch let ContentError.invalidJSON(path, _) {
            #expect(path == "manifest.json")
        }
    }

    @Test func unknownWordClassInFileReportsInvalidJSON() throws {
        let base = try TestSupport.writeContentFolder(
            manifest: manifest([ref(1)]), levels: [level(1, [TestSupport.word("w.a", "가", "A")])]
        )
        defer { try? FileManager.default.removeItem(at: base) }
        let url = base.appendingPathComponent("levels/level-01.json")
        let text = try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "\"noun\"", with: "\"gerund\"")
        try Data(text.utf8).write(to: url)
        #expect(throws: ContentError.self) {
            try ContentLoader.load(baseURL: base, preferredLanguages: ["de"])
        }
    }

    @Test func itemWithoutMeaningForLocaleFails() throws {
        let item = ContentItem(id: "w.a", korean: "가", wordClass: .noun, meanings: [
            "en": LocalizedMeaning(primary: "a", accepted: ["a"]),
        ])
        try withFolder(manifest: manifest([ref(1)]), levels: [level(1, [item])]) { base in
            #expect(throws: ContentError.missingMeaning(itemID: "w.a", locale: "de")) {
                try ContentLoader.load(baseURL: base, preferredLanguages: ["de"])
            }
        }
    }

    @Test func loaderDoesNotValidateContent() throws {
        let dup = TestSupport.word("w.a", "가", "A")
        let content = try withFolder(manifest: manifest([ref(1)]), levels: [level(1, [dup, dup])]) {
            try ContentLoader.load(baseURL: $0, preferredLanguages: ["de"])
        }
        #expect(content.allItems.count == 2)
    }

    @Test func loadsBundledContent() throws {
        let content = try ContentLoader.load(baseURL: ContentLoader.bundledBaseURL, preferredLanguages: ["de"])
        #expect(content.locale == "de")
        #expect(content.level(number: 1)?.items.count == 20)
        #expect(content.item(id: "w.aniyo")?.korean == "아니요")
        #expect(content.levelNumbers == content.manifest.levels.map(\.number).sorted())
    }

    @Test func loadBundledMatchesExplicitLoad() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["fr"])
        #expect(content.locale == "de")
        #expect(try TestSupport.bundledItem("물").id == content.allItems.first { $0.korean == "물" }?.id)
    }
}
