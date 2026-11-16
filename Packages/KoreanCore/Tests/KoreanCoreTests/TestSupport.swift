import Foundation
@testable import KoreanCore

/// Shared helpers for all KoreanCore tests. Keep test-file-specific helpers `private` in their
/// own file so names never collide across the test target.
enum TestSupport {
    /// A fixed, readable reference instant: 2026-01-05 10:00:00 UTC (a full hour).
    static let referenceDate = Date(timeIntervalSince1970: 1_767_607_200)

    static let hour: TimeInterval = 3600
    static let day: TimeInterval = 86_400

    /// The content that ships with the package.
    static func bundledContent() throws -> Content {
        try ContentLoader.load(baseURL: ContentLoader.bundledBaseURL, preferredLanguages: ["de"])
    }

    /// An item of bundled level 1 by its Korean form, e.g. `try TestSupport.bundledItem("물")`.
    static func bundledItem(_ korean: String) throws -> ContentItem {
        let content = try bundledContent()
        guard let item = content.allItems.first(where: { $0.korean == korean }) else {
            throw TestSupportError.itemNotFound(korean)
        }
        return item
    }

    /// A hand-built word with German meanings.
    static func word(
        _ id: String,
        _ korean: String,
        _ primary: String,
        accepted: [String]? = nil,
        rejected: [String]? = nil,
        recallHint: String? = nil,
        note: String? = nil,
        acceptedKorean: [String]? = nil,
        wordClass: WordClass = .noun,
        kind: ItemKind = .word,
        examples: [Example]? = nil,
        requires: [String]? = nil
    ) -> ContentItem {
        ContentItem(
            id: id,
            kind: kind,
            korean: korean,
            acceptedKorean: acceptedKorean,
            wordClass: wordClass,
            meanings: ["de": LocalizedMeaning(
                primary: primary,
                accepted: accepted ?? [primary],
                rejected: rejected,
                recallHint: recallHint,
                note: note
            )],
            examples: examples,
            requires: requires
        )
    }

    /// `count` distinct, valid filler words: ids "w.fillaa", "w.fillab", …; Korean forms are
    /// distinct single syllables; meanings "Wort aa", "Wort ab", … (no overlaps).
    static func fillerWords(_ count: Int, prefix: String = "fill", wordClass: WordClass = .noun) -> [ContentItem] {
        (0..<count).map { index in
            let suffix = letters(index)
            // 가 + index * 28 walks through open syllables: 가, 개, 갸, 걔, …
            let syllable = Character(UnicodeScalar(UInt32(0xAC00 + (index % 399) * 28))!)
            return word("w.\(prefix)\(suffix)", String(syllable), "Wort \(suffix)", wordClass: wordClass)
        }
    }

    /// Content built in memory from levels given as item lists. Level numbers start at 1.
    static func content(levels: [[ContentItem]], locale: String = "de") -> Content {
        let levelModels = levels.enumerated().map { index, items in
            Level(level: index + 1, title: [locale: "Level \(index + 1)"], items: items)
        }
        let manifest = ContentManifest(
            schemaVersion: 1,
            contentVersion: "0.0.1",
            defaultLocale: locale,
            locales: [locale],
            levels: levelModels.map { LevelRef(number: $0.level, file: String(format: "levels/level-%02d.json", $0.level)) }
        )
        return Content(manifest: manifest, levels: levelModels, locale: locale)
    }

    /// A state at the given stage. Stages 1–8 get a `nextReviewAt` (default: the reference date).
    static func state(_ itemID: String, stage: Int, nextReviewAt: Date? = nil) -> ItemState {
        ItemState(
            itemID: itemID,
            stage: stage,
            unlockedAt: referenceDate.addingTimeInterval(-30 * day),
            startedAt: stage >= 1 ? referenceDate.addingTimeInterval(-20 * day) : nil,
            nextReviewAt: (1...8).contains(stage) ? (nextReviewAt ?? referenceDate) : nil,
            burnedAt: stage >= 9 ? referenceDate.addingTimeInterval(-day) : nil
        )
    }

    /// Writes a content folder (manifest + level files) into a fresh temporary directory and
    /// returns its URL. Remove it with `try? FileManager.default.removeItem(at:)` when done.
    static func writeContentFolder(manifest: ContentManifest, levels: [Level]) throws -> URL {
        let base = try makeTemporaryDirectory()
        let encoder = JSONEncoder()
        try encoder.encode(manifest).write(to: base.appendingPathComponent("manifest.json"))
        for (ref, level) in zip(manifest.levels, levels) {
            let url = base.appendingPathComponent(ref.file)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoder.encode(level).write(to: url)
        }
        return base
    }

    static func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("KoreanCoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func letters(_ index: Int) -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz")
        return String([alphabet[(index / 26) % 26], alphabet[index % 26]])
    }
}

enum TestSupportError: Error {
    case itemNotFound(String)
}
