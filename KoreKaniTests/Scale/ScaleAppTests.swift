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

    /// R23, R24: the streak needs the review logs at every launch. 40,000 logs are about eight
    /// answers for each of the 5,000 words, spread over three years.
    @Test func longHistoryStaysQuick() {
        let clock = ContinuousClock()
        let logCount = 40_000
        let model = AppModel.preview(content: Self.bigContent(), clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, _, now in
            for index in 0..<logCount {
                let row = ReviewLog()
                row.itemID = "w.sb"
                row.reviewedAt = now.addingTimeInterval(-Double(index) * 2_400)
                row.fromStage = 4
                row.toStage = index.isMultiple(of: 2) ? 5 : 3
                row.isReview = true
                store.context.insert(row)
            }
            try? store.context.save()
        }
        let launch = clock.measure { model.start() }
        let streak = clock.measure { _ = model.streak }
        let history = clock.measure { _ = model.progressHistory() }
        #expect(model.activeDays.count > 1_000)
        #expect(launch < .milliseconds(800), "start took \(launch)")
        #expect(streak < .milliseconds(100), "streak took \(streak)")
        #expect(history < .seconds(2), "history took \(history)")
    }

    /// R27: saving and loading 5,200 words with 40,000 logs. Both are rare and show a spinner or a
    /// short pause; they must not take long enough to look broken.
    @Test func bigBackupStaysUsable() throws {
        let clock = ContinuousClock()
        let model = AppModel.preview(content: Self.bigContent(), clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, _, now in
            store.markLevelsKnown(through: 99, at: now)
            for index in 0..<40_000 {
                let row = ReviewLog()
                row.itemID = "w.sb"
                row.reviewedAt = now.addingTimeInterval(-Double(index) * 2_400)
                row.fromStage = 4
                row.toStage = 5
                row.isReview = true
                store.context.insert(row)
            }
            try? store.context.save()
        }
        var data = Data()
        let save = try clock.measure { data = try model.makeBackup().encoded() }
        var backup: ProgressBackup?
        let read = try clock.measure { backup = try ProgressBackup.decoded(from: data) }
        let restored = try #require(backup)
        #expect(restored.rows.logs.count > 40_000)
        let load = try clock.measure { try model.restore(restored) }
        #expect(model.states.count == 5200)
        #expect(data.count < 20_000_000, "backup has \(data.count) bytes")
        #expect(save < .seconds(5), "saving took \(save)")
        #expect(read < .seconds(5), "reading took \(read)")
        #expect(load < .seconds(20), "loading took \(load)")
        Attachment.record("bytes \(data.count), save \(save), read \(read), load \(load)", named: "backup-times.txt")
    }
}
