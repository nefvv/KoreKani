import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// Content plan v2 (content.md §5): about 5000 words. The store and the model with every level
/// unlocked must stay quick, since `refresh()` runs after each saved answer.
@MainActor
@Suite("ScaleAppTests")
struct ScaleAppTests {
    /// 100 levels × 52 words with valid, distinct Korean forms.
    static func bigContent() -> Content {
        var serial = 0
        let levels = (1...100).map { number in
            let items = (0..<52).map { _ -> ContentItem in
                serial += 1
                let a = Character(UnicodeScalar(0xAC00 + (serial / 100) * 28)!)
                let b = Character(UnicodeScalar(0xAC00 + (serial % 100) * 28)!)
                return ContentItem(
                    id: "w.s\(String(serial, radix: 26).map { Character(UnicodeScalar(($0.wholeNumberValue ?? Int($0.asciiValue! - 87)) + 97)!) }.map(String.init).joined())",
                    korean: String(a) + String(b) + "다",
                    wordClass: .noun,
                    meanings: ["de": LocalizedMeaning(primary: "wort \(serial)", accepted: [])]
                )
            }
            return Level(level: number, title: ["de": "Level \(number)"], items: items)
        }
        let manifest = ContentManifest(
            schemaVersion: 1, contentVersion: "0.0.1", defaultLocale: "de", locales: ["de"],
            levels: levels.map { LevelRef(number: $0.level, file: "levels/level-\($0.level).json") }
        )
        return Content(manifest: manifest, levels: levels, locale: "de")
    }

    @Test func everythingUnlockedStaysQuick() {
        let content = Self.bigContent()
        let clock = ContinuousClock()
        var skip = Duration.zero
        let model = AppModel.preview(content: content, clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, content, now in
            skip = clock.measure { store.markLevelsKnown(through: 99, at: now) }
            let last = content.levels[99].items.map {
                ItemState(itemID: $0.id, stage: 2, unlockedAt: now, startedAt: now, nextReviewAt: now)
            }
            store.overwrite(last, at: now)
        }
        #expect(model.states.count == 5200)
        // A placement result of "level 100": a one-off, measured at about 7 s in a debug simulator.
        #expect(skip < .seconds(20), "skipping 99 levels took \(skip)")

        let refresh = clock.measure { model.refresh() }
        #expect(refresh < .milliseconds(500), "refresh took \(refresh)")

        var session: ReviewSession?
        let build = clock.measure { session = model.makeReviewSession() }
        #expect(build < .seconds(1), "review session took \(build)")
        #expect(session?.totalItems == 52)

        let save = clock.measure {
            if let question = session?.current { model.save(ItemResult(itemID: question.itemID, stageBefore: 2, incorrectAnswers: 0)) }
        }
        #expect(save < .milliseconds(200), "save took \(save)")
        #expect(model.practiceCount(.harvested) == 5148)
    }
}
