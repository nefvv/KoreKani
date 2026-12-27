import Testing
import KoreanCore
@testable import KoreKani

@MainActor
struct BrowseGridTests {
    private let content = Fixture.content(itemsPerLevel: [3, 2, 2, 1])

    /// Levels 1–3 unlocked, 4 locked.
    private func levels() -> [WordBrowserLevel] {
        content.levels.map {
            let isUnlocked = $0.level < 4
            return WordBrowserLevel(
                level: $0.level, title: "Titel \($0.level)", isUnlocked: isUnlocked,
                itemCount: $0.items.count, items: isUnlocked ? $0.items : []
            )
        }
    }

    private func states() -> [ItemState] {
        // Level 1: two words known, one below stage 5. Level 2: all known. Level 3: all harvested.
        var states = Fixture.states(content, level: 1, stage: 5, nextReview: Fixture.date)
        states[2].stage = 4
        states += Fixture.states(content, level: 2, stage: 8, nextReview: Fixture.date)
        states[states.count - 1].stage = 9
        states += Fixture.states(content, level: 3, stage: 9, nextReview: nil)
        return states
    }

    private func tiles(current: Int? = 3) -> [BrowseLevelTile] {
        BrowseGrid.tiles(levels(), stages: BrowseGrid.stages(states()), currentLevel: current)
    }

    @Test func statusAndProgressForAllFourStates() {
        let tiles = tiles()
        #expect(tiles.map(\.status) == [.inProgress, .done, .harvested, .locked])
        #expect(tiles.map(\.known) == [2, 2, 2, 0])
        #expect(tiles.map(\.harvested) == [0, 1, 2, 0])
        #expect(tiles[0].knownFraction == 2.0 / 3.0)
        #expect(tiles[1].harvestedFraction == 0.5)
        #expect(tiles[3].total == 1)
    }

    @Test func emptyStateListLeavesUnlockedLevelsInProgress() {
        let tiles = BrowseGrid.tiles(levels(), stages: BrowseGrid.stages([]), currentLevel: nil)
        #expect(tiles.map(\.status) == [.inProgress, .inProgress, .inProgress, .locked])
        #expect(tiles.allSatisfy { $0.known == 0 && !$0.isCurrent })
    }

    @Test func marksOnlyTheCurrentLevel() {
        #expect(tiles(current: 2).filter(\.isCurrent).map(\.level) == [2])
    }

    @Test func sectionsOfTenWithPartialLastSection() {
        let many = (1...25).map {
            WordBrowserLevel(level: $0, title: "", isUnlocked: false, itemCount: 1, items: [])
        }
        let sections = BrowseGrid.sections(BrowseGrid.tiles(many, stages: [:], currentLevel: nil))
        #expect(sections.map(\.first) == [1, 11, 21])
        #expect(sections.map(\.last) == [10, 20, 25])
        #expect(sections.map(\.tiles.count) == [10, 10, 5])
        #expect(BrowseGrid.sections([]).isEmpty)
    }

    @Test func legendCounts() {
        #expect(BrowseGrid.legendCounts(tiles()) == [.inProgress: 1, .done: 1, .harvested: 1, .locked: 1])
        #expect(BrowseGrid.legendCounts([])[.harvested] == nil)
    }

    @Test func columnsShrinkAsTextGrows() {
        #expect(BrowseGrid.columnCount(isAccessibilitySize: false, isLargestSizes: false, isLargeText: false) == 5)
        #expect(BrowseGrid.columnCount(isAccessibilitySize: false, isLargestSizes: false, isLargeText: true) == 4)
        #expect(BrowseGrid.columnCount(isAccessibilitySize: true, isLargestSizes: false, isLargeText: true) == 3)
        #expect(BrowseGrid.columnCount(isAccessibilitySize: true, isLargestSizes: true, isLargeText: true) == 2)
    }

    @Test func voiceOverTexts() {
        let tiles = tiles()
        #expect(tiles[0].accessibilityText == "Level 1, Titel 1, in Arbeit, 2 von 3 Wörtern gefestigt")
        #expect(tiles[2].accessibilityText == "Level 3, Titel 3, geerntet, 2 von 2 Wörtern gefestigt, aktuelles Level")
        #expect(tiles[3].accessibilityText == "Level 4, gesperrt, 1 Wort")
    }
}
