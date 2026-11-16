import Testing
import Foundation
@testable import KoreanCore

@Suite struct StageTests {
    @Test func tenStages() {
        #expect(Stage.allCases.map(\.rawValue) == Array(0...9))
    }

    @Test(arguments: [(0, nil), (1, 4), (2, 8), (3, 23), (4, 47), (5, 167), (6, 335), (7, 719), (8, 2879), (9, nil)] as [(Int, Int?)])
    func intervals(stage: Int, hours: Int?) throws {
        let value = try #require(Stage(rawValue: stage))
        #expect(value.intervalHours == hours)
        #expect(value.interval == hours.map { Double($0) * 3600 })
    }

    @Test(arguments: [(-3, 0), (0, 0), (5, 5), (9, 9), (12, 9)])
    func clampingInit(value: Int, expected: Int) {
        #expect(Stage(clamping: value).rawValue == expected)
    }

    @Test(arguments: [
        (0, StageGroup.new), (1, .seedling), (4, .seedling), (5, .plant), (6, .plant),
        (7, .tree), (8, .blossom), (9, .harvested),
    ])
    func groups(stage: Int, group: StageGroup) {
        #expect(Stage(clamping: stage).group == group)
        #expect(group.stages.contains(stage))
    }

    @Test func groupRangesCoverAllStagesOnce() {
        let covered = StageGroup.allCases.flatMap { Array($0.stages) }
        #expect(covered == Array(0...9))
    }

    @Test func reviewAndKnownFlags() {
        #expect(Stage.allCases.filter(\.isInReview).map(\.rawValue) == Array(1...8))
        #expect(Stage.allCases.filter(\.isKnown).map(\.rawValue) == Array(5...9))
        #expect(Stage.knownThreshold == 5)
    }

    @Test(arguments: [(1, 1), (4, 4), (5, 1), (6, 2), (0, nil), (7, nil), (9, nil)] as [(Int, Int?)])
    func numberInGroup(stage: Int, expected: Int?) {
        #expect(Stage(clamping: stage).numberInGroup == expected)
    }

    @Test func ordering() {
        #expect(Stage.seedling1 < Stage.plant1)
        #expect(Stage.allCases.sorted() == Stage.allCases)
    }

    @Test func countsContainEveryGroup() {
        let states = [
            TestSupport.state("a", stage: 0), TestSupport.state("b", stage: 1),
            TestSupport.state("c", stage: 3), TestSupport.state("d", stage: 9),
        ]
        let counts = StageGroup.counts(in: states)
        #expect(counts[.new] == 1)
        #expect(counts[.seedling] == 2)
        #expect(counts[.plant] == 0)
        #expect(counts[.tree] == 0)
        #expect(counts[.blossom] == 0)
        #expect(counts[.harvested] == 1)
        #expect(counts.count == StageGroup.allCases.count)
    }

    @Test func countsOfNothingAreZero() {
        #expect(StageGroup.counts(in: []).values.allSatisfy { $0 == 0 })
    }
}
