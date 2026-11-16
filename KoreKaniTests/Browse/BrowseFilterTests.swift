import Testing
import KoreanCore
@testable import KoreKani

@MainActor
struct BrowseFilterTests {
    private func levels() throws -> [WordBrowserLevel] {
        let content = Fixture.content(itemsPerLevel: [3, 2, 4])
        let model = AppModel.preview(content: content, defaults: Fixture.defaults())
        return model.wordBrowserLevels
    }

    @Test func emptyQueryKeepsEverythingIncludingLocked() throws {
        let all = try levels()
        let result = WordListFilter.sections(all, query: "  ", locale: "de")
        #expect(result.map(\.level) == [1, 2, 3])
        #expect(result.filter { !$0.isUnlocked }.count == 2)
    }

    @Test func matchesGermanMeaningNormalized() throws {
        let result = WordListFilter.sections(try levels(), query: "BEDEUTUNG 1 2", locale: "de")
        #expect(result.count == 1)
        #expect(result[0].items.map(\.id) == [Fixture.itemID(level: 1, index: 2)])
    }

    @Test func matchesKoreanForm() throws {
        let item = Fixture.item(level: 1, index: 1)
        let result = WordListFilter.sections(try levels(), query: item.korean, locale: "de")
        #expect(result.flatMap(\.items).map(\.id) == [item.id])
    }

    @Test func searchDropsLockedLevelsAndEmptySections() throws {
        let result = WordListFilter.sections(try levels(), query: "bedeutung", locale: "de")
        #expect(result.map(\.level) == [1])
        #expect(WordListFilter.sections(try levels(), query: "zzz", locale: "de").isEmpty)
    }

    @Test func matchesAcceptedMeanings() {
        let item = ContentItem(
            id: "x", korean: "가다", wordClass: .verb,
            meanings: ["de": LocalizedMeaning(primary: "gehen", accepted: ["laufen"])]
        )
        #expect(WordListFilter.matches(item, query: "Laufen", locale: "de"))
        #expect(!WordListFilter.matches(item, query: "springen", locale: "de"))
    }

    @Test func synonymAddingTrimsAndRejectsDuplicates() {
        #expect(BrowseSynonyms.adding("  Haus ", to: []) == ["Haus"])
        #expect(BrowseSynonyms.adding("haus", to: ["Haus"]) == nil)
        #expect(BrowseSynonyms.adding("   ", to: ["Haus"]) == nil)
    }

    @Test func matchesUmlautsArticlesAndAcceptedKorean() {
        let item = ContentItem(
            id: "y", korean: "아니요", acceptedKorean: ["아뇨"], wordClass: .expression,
            meanings: ["de": LocalizedMeaning(primary: "das Mädchen", accepted: [])]
        )
        #expect(WordListFilter.matches(item, query: "maedchen", locale: "de"))
        #expect(WordListFilter.matches(item, query: "Das MÄDCHEN", locale: "de"))
        #expect(WordListFilter.matches(item, query: "아뇨", locale: "de"))
        #expect(WordListFilter.matches(item, query: "아니", locale: "de"))
    }

    @Test func matchesUserSynonyms() throws {
        let id = Fixture.itemID(level: 1, index: 0)
        let result = WordListFilter.sections(try levels(), query: "Eselsbrücke", locale: "de") {
            $0 == id ? ["Eselsbrücke"] : []
        }
        #expect(result.flatMap(\.items).map(\.id) == [id])
    }

    @Test func synonymAddingComparesNormalizedAndRejectsHangul() {
        #expect(BrowseSynonyms.adding("Mädchen", to: ["maedchen"]) == nil)
        #expect(BrowseSynonyms.adding("der Hund", to: ["Hund"]) == nil)
        #expect(BrowseSynonyms.adding("...", to: []) == nil)
        #expect(BrowseSynonyms.adding("물", to: []) == nil)
        #expect(BrowseSynonyms.adding("Hündin", to: ["Hund"]) == ["Hund", "Hündin"])
    }

    @Test func lockedRowUsesSingularAndPlural() {
        let one = String(localized: "browse.locked \(4) \(1)", table: "Browse")
        let many = String(localized: "browse.locked \(4) \(20)", table: "Browse")
        #expect(one == "Level 4 · 1 Wort · gesperrt")
        #expect(many == "Level 4 · 20 Wörter · gesperrt")
    }
}

/// The T6.7 "done when": an added synonym counts in Meaning checking, and "Wieder lernen" puts a
/// harvested word back to stage 1 with its review 4 hours after the full hour.
@MainActor
struct BrowseDetailTests {
    private let id = Fixture.itemID(level: 1, index: 0)

    private func model(stage: Int) -> AppModel {
        let content = Fixture.content(itemsPerLevel: [2])
        return AppModel.preview(content: content, clock: FixedClock(Fixture.date), defaults: Fixture.defaults()) { store, content, now in
            store.overwrite(Fixture.states(content, level: 1, stage: stage, nextReview: now), at: now)
        }
    }

    @Test func addedSynonymIsAcceptedInMeaningChecking() throws {
        let model = model(stage: 3)
        let item = try #require(model.item(for: id))
        let state = try #require(model.state(for: id))
        let updated = try #require(BrowseSynonyms.adding(" Merkwort ", to: state.userSynonyms))
        model.updateSynonyms(itemID: id, updated)
        let synonyms = try #require(model.state(for: id)).userSynonyms
        #expect(synonyms == ["Merkwort"])
        #expect(GermanAnswerChecker.check("merkwort", item: item, locale: "de", userSynonyms: synonyms) == .correct)
    }

    @Test func relearnReturnsHarvestedWordToStageOne() throws {
        let model = model(stage: 9)
        model.updateNote(itemID: id, "Notiz")
        #expect(model.relearn(itemID: id))
        let state = try #require(model.state(for: id))
        #expect(state.stage == 1)
        #expect(state.nextReviewAt == Fixture.fourHoursAfterFullHour)
        #expect(state.userNote == "Notiz")
    }
}
