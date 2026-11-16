import Foundation

/// The ten SRS stages (design §3). Stage numbers are stored and passed around as `Int`;
/// this enum carries what belongs to each number.
public enum Stage: Int, Sendable, CaseIterable, Codable, Comparable {
    case new = 0
    case seedling1 = 1
    case seedling2 = 2
    case seedling3 = 3
    case seedling4 = 4
    case plant1 = 5
    case plant2 = 6
    case tree = 7
    case blossom = 8
    case harvested = 9

    /// An item at this stage or above is "known" and counts for the level unlock (R3.3).
    public static let knownThreshold = 5

    /// The stage for a stored number; values outside 0…9 are clamped.
    public init(clamping value: Int) {
        self = Stage(rawValue: min(max(value, 0), 9)) ?? .new
    }

    public static func < (lhs: Stage, rhs: Stage) -> Bool { lhs.rawValue < rhs.rawValue }

    public var group: StageGroup {
        switch self {
        case .new: .new
        case .seedling1, .seedling2, .seedling3, .seedling4: .seedling
        case .plant1, .plant2: .plant
        case .tree: .tree
        case .blossom: .blossom
        case .harvested: .harvested
        }
    }

    /// Hours until the next review after an item arrives at this stage.
    /// `nil` for stage 0 (lesson-ready) and stage 9 (no more reviews).
    public var intervalHours: Int? {
        switch self {
        case .new, .harvested: nil
        case .seedling1: 4
        case .seedling2: 8
        case .seedling3: 23
        case .seedling4: 47
        case .plant1: 167
        case .plant2: 335
        case .tree: 719
        case .blossom: 2879
        }
    }

    public var interval: TimeInterval? {
        intervalHours.map { TimeInterval($0) * 3600 }
    }

    public var isInReview: Bool { (1...8).contains(rawValue) }

    public var isKnown: Bool { rawValue >= Stage.knownThreshold }

    /// Position inside the group for names like "Keimling II": 1…4 for seedlings,
    /// 1…2 for plants, `nil` for groups with a single stage.
    public var numberInGroup: Int? {
        switch group {
        case .seedling, .plant: rawValue - group.stages.lowerBound + 1
        case .new, .tree, .blossom, .harvested: nil
        }
    }
}

/// Stages as shown to the learner (design §3). UI names, icons and colors live in the app.
public enum StageGroup: String, Sendable, CaseIterable, Codable {
    case new
    case seedling
    case plant
    case tree
    case blossom
    case harvested

    public var stages: ClosedRange<Int> {
        switch self {
        case .new: 0...0
        case .seedling: 1...4
        case .plant: 5...6
        case .tree: 7...7
        case .blossom: 8...8
        case .harvested: 9...9
        }
    }

    /// Number of items per group (R2.5). Every group is present in the result, with 0 if empty.
    public static func counts(in states: [ItemState]) -> [StageGroup: Int] {
        var result = Dictionary(uniqueKeysWithValues: StageGroup.allCases.map { ($0, 0) })
        for state in states {
            result[state.stageGroup, default: 0] += 1
        }
        return result
    }
}
