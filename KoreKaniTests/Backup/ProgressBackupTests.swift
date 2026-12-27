import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// R27: a backup brings everything back, and a bad file changes nothing.
@MainActor
@Suite("ProgressBackupTests")
struct ProgressBackupTests {
    private let day: TimeInterval = 86_400
    private let first = Fixture.itemID(level: 1, index: 0)
    private let second = Fixture.itemID(level: 1, index: 1)

    private func makeModel(clock: FixedClock = FixedClock(Fixture.date), levels: [Int] = [10, 10]) -> AppModel {
        AppModel.preview(content: Fixture.content(itemsPerLevel: levels), clock: clock, defaults: Fixture.defaults())
    }

    /// Lessons, a wrong review, a skip, own words, practice and a past vacation.
    private func usedModel() -> AppModel {
        // Not a round number: the dates must come back exactly.
        let clock = FixedClock(Fixture.date.addingTimeInterval(0.123_456_7))
        let model = makeModel(clock: clock)
        model.passLesson(itemID: first)
        model.passLesson(itemID: second)
        clock.advance(by: day)
        model.save(ItemResult(itemID: first, stageBefore: 1, incorrectAnswers: 0))
        model.save(ItemResult(itemID: second, stageBefore: 1, incorrectAnswers: 2))
        model.markKnown(itemID: Fixture.itemID(level: 1, index: 2))
        model.updateSynonyms(itemID: first, ["eigenes Wort", "zweites"])
        model.updateNote(itemID: first, "Meine Notiz „mit“ Zeichen\nund Zeile")
        model.startVacation()
        clock.advance(by: 3 * day)
        model.endVacation()
        clock.advance(by: day)
        model.recordPracticeFinished()
        return model
    }

    @Test func everythingComesBackOnAnotherPhone() throws {
        let old = usedModel()
        let backup = try old.makeBackup()
        let file = try backup.encoded()
        let read = try ProgressBackup.decoded(from: file)
        #expect(read == backup)
        #expect(read.learnedCount == 3)

        let new = makeModel(clock: FixedClock(old.now))
        #expect(new.learnedWordCount == 0)
        try new.restore(read)
        #expect(new.states == old.states)
        #expect(new.unlockedLevels == old.unlockedLevels)
        #expect(new.streak == old.streak)
        #expect(new.progressHistory() == old.progressHistory())
        #expect(new.state(for: first)?.userSynonyms == ["eigenes Wort", "zweites"])
        #expect(new.pendingLevelUp == old.pendingLevelUp)
        #expect(try new.makeBackup().rows == backup.rows)
    }

    @Test func loadingReplacesWhatWasThere() throws {
        let backup = try makeModel().makeBackup()
        let model = usedModel()
        model.settings.lessonBatchSize = 8
        try model.restore(backup)
        #expect(model.learnedWordCount == 0)
        #expect(model.states.count == 10)
        #expect(model.streak.days == 0)
        #expect(model.settings.practiceDays.isEmpty && model.settings.vacationPeriods.isEmpty)
        #expect(model.settings.lessonBatchSize == 8)
    }

    @Test func aRunningVacationGoesOn() throws {
        let old = makeModel()
        old.startVacation()
        let new = makeModel()
        try new.restore(old.makeBackup())
        #expect(new.isOnVacation)
        try new.restore(makeModel().makeBackup())
        #expect(!new.isOnVacation)
    }

    /// Words this app version does not know stay stored for a later one; new ones get their row.
    @Test func otherContentVersionsAreTolerated() throws {
        let old = makeModel(levels: [12])
        old.passLesson(itemID: Fixture.itemID(level: 1, index: 11))
        let new = makeModel(levels: [10])
        try new.restore(old.makeBackup())
        #expect(new.states.count == 10)
        #expect(try new.makeBackup().rows.items.count == 12)

        let bigger = makeModel(levels: [14])
        try bigger.restore(old.makeBackup())
        #expect(bigger.states.count == 14)
        #expect(bigger.state(for: Fixture.itemID(level: 1, index: 11))?.stage == 1)
    }

    @Test func badFilesAreRefused() throws {
        #expect(throws: ProgressBackup.ReadError.unreadable) { try ProgressBackup.decoded(from: Data("hallo".utf8)) }
        #expect(throws: ProgressBackup.ReadError.unreadable) { try ProgressBackup.decoded(from: Data("{\"a\":1}".utf8)) }
        #expect(throws: ProgressBackup.ReadError.newerFormat) { try ProgressBackup.decoded(from: Data("{\"format\":2}".utf8)) }

        var backup = try usedModel().makeBackup()
        let whole = try backup.encoded()
        #expect(throws: ProgressBackup.ReadError.unreadable) { try ProgressBackup.decoded(from: whole.dropLast(20)) }
        backup.rows.items[0].stage = 12
        let impossible = try backup.encoded()
        #expect(throws: ProgressBackup.ReadError.unreadable) { try ProgressBackup.decoded(from: impossible) }
        backup.rows.items = []
        let empty = try backup.encoded()
        #expect(throws: ProgressBackup.ReadError.unreadable) { try ProgressBackup.decoded(from: empty) }
    }

    @Test func aPickedFileIsRead() throws {
        let backup = try usedModel().makeBackup()
        let url = FileManager.default.temporaryDirectory.appending(path: "KoreKaniTests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try backup.encoded().write(to: url)
        #expect(try BackupDocument.read(url) == backup)
        #expect(throws: ProgressBackup.ReadError.unreadable) { try BackupDocument.read(url.appendingPathExtension("missing")) }
    }

    @Test func theLastBackupIsRemembered() {
        let model = makeModel()
        #expect(model.settings.lastBackupAt == nil)
        model.recordBackupSaved()
        #expect(model.settings.lastBackupAt == Fixture.date)
    }
}
