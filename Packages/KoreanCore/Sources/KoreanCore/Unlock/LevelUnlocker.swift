import Foundation

/// Progress of one level towards its unlock threshold (R2.3).
public struct LevelProgressInfo: Sendable, Equatable {
    public let level: Int
    /// Items of the level at stage ≥ 5.
    public let knownCount: Int
    /// `ceil(0.9 × itemCount)`.
    public let threshold: Int
    public let itemCount: Int

    public init(level: Int, knownCount: Int, threshold: Int, itemCount: Int) {
        self.level = level
        self.knownCount = knownCount
        self.threshold = threshold
        self.itemCount = itemCount
    }

    public var isThresholdMet: Bool { knownCount >= threshold }

    /// 0…1, for the progress bar.
    public var fraction: Double {
        threshold > 0 ? min(1, Double(knownCount) / Double(threshold)) : 1
    }
}

/// The level unlock rule (design §3, R3.3–R3.5, R3.7).
public enum LevelUnlocker {
    public struct Evaluation: Sendable, Equatable {
        /// Levels to unlock now, ascending. Empty when nothing changes.
        public let levelsToUnlock: [Int]
        /// The last level of the content is unlocked (or about to be) and its threshold is met.
        public let lastLevelComplete: Bool

        public init(levelsToUnlock: [Int], lastLevelComplete: Bool) {
            self.levelsToUnlock = levelsToUnlock
            self.lastLevelComplete = lastLevelComplete
        }
    }

    /// `ceil(0.9 × itemCount)`: 20 → 18, 15 → 14.
    public static func threshold(itemCount: Int) -> Int {
        (max(itemCount, 0) * 9 + 9) / 10
    }

    /// Known count and threshold of one level, using the current content. `nil` when the level
    /// does not exist in the content.
    public static func progress(level: Int, states: [ItemState], content: Content) -> LevelProgressInfo? {
        guard let levelModel = content.level(number: level) else { return nil }
        let knownIDs = Set(states.filter(\.isKnown).map(\.itemID))
        let known = levelModel.items.filter { knownIDs.contains($0.id) }.count
        return LevelProgressInfo(
            level: level,
            knownCount: known,
            threshold: threshold(itemCount: levelModel.items.count),
            itemCount: levelModel.items.count
        )
    }

    /// The highest unlocked level that exists in the current content.
    public static func highestUnlockedLevel(unlockedLevels: Set<Int>, content: Content) -> Int? {
        unlockedLevels.filter { content.level(number: $0) != nil }.max()
    }

    /// Design §3:
    ///
    ///     level L = highest unlocked level
    ///     if knownCount(L) >= threshold(L):
    ///         if L+1 exists: unlock L+1, then repeat
    ///         else:          L is complete
    ///
    /// Runs in a loop, so several levels can unlock at once. With no unlocked level at all it
    /// returns nothing to unlock (first launch is handled by the store's reconciliation).
    /// `states` may contain items of any level; items missing from the content are ignored.
    public static func evaluate(unlockedLevels: Set<Int>, states: [ItemState], content: Content) -> Evaluation {
        guard var current = highestUnlockedLevel(unlockedLevels: unlockedLevels, content: content) else {
            return Evaluation(levelsToUnlock: [], lastLevelComplete: false)
        }
        var unlocked: [Int] = []
        while let info = progress(level: current, states: states, content: content), info.isThresholdMet {
            guard content.level(number: current + 1) != nil else {
                return Evaluation(levelsToUnlock: unlocked, lastLevelComplete: true)
            }
            current += 1
            unlocked.append(current)
        }
        return Evaluation(levelsToUnlock: unlocked, lastLevelComplete: false)
    }
}
