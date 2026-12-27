import Foundation
import KoreanCore

/// Where a level stands in the grid (R7.1). The states are exclusive: a harvested level is not
/// also counted as done.
enum BrowseLevelStatus: CaseIterable, Sendable {
    case locked, inProgress, done, harvested

    var symbolName: String {
        switch self {
        case .locked: "lock.fill"
        case .inProgress: "book.fill"
        case .done: "checkmark.seal.fill"
        case .harvested: "basket.fill"
        }
    }

    var displayName: LocalizedStringResource {
        switch self {
        case .locked: LocalizedStringResource("browse.status.locked", table: "Browse")
        case .inProgress: LocalizedStringResource("browse.status.inProgress", table: "Browse")
        case .done: LocalizedStringResource("browse.status.done", table: "Browse")
        case .harvested: LocalizedStringResource("browse.status.harvested", table: "Browse")
        }
    }
}

/// One square of the level grid.
struct BrowseLevelTile: Identifiable, Equatable, Sendable {
    let level: Int
    /// Content data in the content locale.
    let title: String
    let status: BrowseLevelStatus
    let total: Int
    /// Words at stage ≥ 5.
    let known: Int
    /// Words at stage 9.
    let harvested: Int
    let isCurrent: Bool

    var id: Int { level }
    var knownFraction: Double { total > 0 ? Double(known) / Double(total) : 0 }
    var harvestedFraction: Double { total > 0 ? Double(harvested) / Double(total) : 0 }

    /// What VoiceOver says for the whole square.
    var accessibilityText: String {
        if status == .locked {
            return String(localized: "browse.tile.locked \(level) \(total)", table: "Browse")
        }
        var parts = [
            String(localized: "browse.level.title \(level)", table: "Browse"),
            title,
            String(localized: status.displayName),
            String(localized: "browse.tile.known \(known) \(total)", table: "Browse"),
        ]
        if isCurrent { parts.append(String(localized: "browse.tile.current", table: "Browse")) }
        return parts.joined(separator: ", ")
    }
}

/// Up to ten levels under one header ("Level 1–10").
struct BrowseLevelSection: Identifiable, Equatable, Sendable {
    let first: Int
    let last: Int
    let tiles: [BrowseLevelTile]

    var id: Int { first }
}

/// Pure logic of the level grid, kept out of the view for tests.
enum BrowseGrid {
    /// Stage by item id, built once per body so no level searches the states per word.
    static func stages(_ states: [ItemState]) -> [String: Int] {
        Dictionary(states.map { ($0.itemID, $0.stage) }, uniquingKeysWith: { first, _ in first })
    }

    static func tiles(_ levels: [WordBrowserLevel], stages: [String: Int], currentLevel: Int?) -> [BrowseLevelTile] {
        levels.map { level in
            var known = 0
            var harvested = 0
            for item in level.items {
                let stage = stages[item.id] ?? 0
                if stage >= Stage.knownThreshold { known += 1 }
                if stage >= 9 { harvested += 1 }
            }
            let total = level.itemCount
            let status: BrowseLevelStatus = if !level.isUnlocked {
                .locked
            } else if total > 0, harvested == total {
                .harvested
            } else if total > 0, known == total {
                .done
            } else {
                .inProgress
            }
            return BrowseLevelTile(
                level: level.level, title: level.title, status: status, total: total,
                known: known, harvested: harvested, isCurrent: level.level == currentLevel
            )
        }
    }

    /// Groups by decade of the level number; `tiles` are ascending.
    static func sections(_ tiles: [BrowseLevelTile]) -> [BrowseLevelSection] {
        Dictionary(grouping: tiles) { ($0.level - 1) / 10 }
            .sorted { $0.key < $1.key }
            .compactMap { _, group in
                guard let first = group.first, let last = group.last else { return nil }
                return BrowseLevelSection(first: first.level, last: last.level, tiles: group)
            }
    }

    static func legendCounts(_ tiles: [BrowseLevelTile]) -> [BrowseLevelStatus: Int] {
        tiles.reduce(into: [:]) { $0[$1.status, default: 0] += 1 }
    }

    /// Five squares per row on an iPhone, fewer and larger ones as text grows.
    static func columnCount(isAccessibilitySize: Bool, isLargestSizes: Bool, isLargeText: Bool) -> Int {
        if isLargestSizes { return 2 }
        if isAccessibilitySize { return 3 }
        return isLargeText ? 4 : 5
    }
}
