import Foundation
import KoreanCore
@testable import KoreKani

/// Small hand-built content and helpers for the app tests. Independent of the bundled levels.
enum Fixture {
    /// 2026-11-16 09:30 UTC.
    static let date = Date(timeIntervalSince1970: 1_794_821_400)
    /// `floorToHour(date) + 4 h` = 13:00 UTC.
    static let fourHoursAfterFullHour = Date(timeIntervalSince1970: 1_794_834_000)

    static func itemID(level: Int, index: Int) -> String { "t.\(level).\(index)" }

    /// One level per entry of `itemsPerLevel`, numbered from 1. Every item has a distinct
    /// two-syllable Korean form and a distinct German meaning ("bedeutung <level> <index>").
    /// `dropping` leaves out items, to model a content update that removed them.
    static func content(itemsPerLevel: [Int], dropping: Set<String> = []) -> Content {
        let levels = itemsPerLevel.enumerated().map { offset, count in
            let number = offset + 1
            let items = (0..<count).map { item(level: number, index: $0) }.filter { !dropping.contains($0.id) }
            return Level(level: number, title: ["de": "Level \(number)"], items: items)
        }
        let manifest = ContentManifest(
            schemaVersion: 1,
            contentVersion: "0.0.1",
            defaultLocale: "de",
            locales: ["de"],
            levels: levels.map { LevelRef(number: $0.level, file: "levels/level-\($0.level).json") }
        )
        return Content(manifest: manifest, levels: levels, locale: "de")
    }

    static func item(level: Int, index: Int) -> ContentItem {
        let first = Character(UnicodeScalar(0xAC00 + (level * 40 + index) * 28)!)
        return ContentItem(
            id: itemID(level: level, index: index),
            korean: String(first) + "다",
            wordClass: .noun,
            meanings: ["de": LocalizedMeaning(primary: "bedeutung \(level) \(index)", accepted: [])]
        )
    }

    @MainActor
    static func store(_ content: Content) throws -> ProgressStore {
        ProgressStore(container: try ProgressStore.makeContainer(inMemory: true), content: content)
    }

    /// A fresh, empty defaults suite.
    static func defaults() -> UserDefaults {
        let name = "KoreKaniTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    /// States for all items of `level` at `stage`, due `nextReview` (or unscheduled for 0 and 9).
    static func states(_ content: Content, level: Int, stage: Int, nextReview: Date?) -> [ItemState] {
        (content.level(number: level)?.items ?? []).map {
            ItemState(
                itemID: $0.id,
                stage: stage,
                unlockedAt: date,
                startedAt: stage > 0 ? date : nil,
                nextReviewAt: (1...8).contains(stage) ? nextReview : nil,
                burnedAt: stage == 9 ? date : nil
            )
        }
    }

    /// The correct answer to a question, whatever its mode.
    static func correctAnswer(to question: Question, locale: String = "de") -> Answer {
        switch question.mode {
        case .multipleChoice: .choice(itemID: question.itemID)
        case .typingGerman: .text(question.item.meaning(for: locale).primary)
        case .typingKorean, .syllableTiles: .text(question.item.korean)
        }
    }
}
