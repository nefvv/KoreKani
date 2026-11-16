import Foundation

/// The loaded content: manifest, all levels, and the locale used for meanings.
public struct Content: Sendable {
    public let manifest: ContentManifest
    /// Sorted by level number.
    public let levels: [Level]
    /// The locale all meanings are read in (design §2, Locale resolution).
    public let locale: String

    private let itemsByID: [String: ContentItem]
    private let positionsByID: [String: ItemPosition]

    /// Where an item sits in the content. Lessons follow this order (R4.2).
    public struct ItemPosition: Sendable, Equatable, Comparable {
        public let level: Int
        public let index: Int

        public init(level: Int, index: Int) {
            self.level = level
            self.index = index
        }

        public static func < (lhs: ItemPosition, rhs: ItemPosition) -> Bool {
            (lhs.level, lhs.index) < (rhs.level, rhs.index)
        }
    }

    public init(manifest: ContentManifest, levels: [Level], locale: String) {
        self.manifest = manifest
        self.levels = levels.sorted { $0.level < $1.level }
        self.locale = locale

        var items: [String: ContentItem] = [:]
        var positions: [String: ItemPosition] = [:]
        for level in self.levels {
            for (index, item) in level.items.enumerated() where items[item.id] == nil {
                items[item.id] = item
                positions[item.id] = ItemPosition(level: level.level, index: index)
            }
        }
        itemsByID = items
        positionsByID = positions
    }

    /// Every item, by level and then by position in the level file.
    public var allItems: [ContentItem] {
        levels.flatMap(\.items)
    }

    public var levelNumbers: [Int] {
        levels.map(\.level)
    }

    public var lastLevelNumber: Int? {
        levels.last?.level
    }

    public func level(number: Int) -> Level? {
        levels.first { $0.level == number }
    }

    public func item(id: String) -> ContentItem? {
        itemsByID[id]
    }

    public func contains(itemID: String) -> Bool {
        itemsByID[itemID] != nil
    }

    public func position(ofItem id: String) -> ItemPosition? {
        positionsByID[id]
    }

    public func levelNumber(ofItem id: String) -> Int? {
        positionsByID[id]?.level
    }

    /// Locale resolution (design §2): the first preferred language that the content offers,
    /// else the manifest's default. "de-DE" matches "de".
    public static func resolveLocale(preferredLanguages: [String], manifest: ContentManifest) -> String {
        for language in preferredLanguages {
            let lowered = language.lowercased()
            if let exact = manifest.locales.first(where: { $0.lowercased() == lowered }) {
                return exact
            }
            let base = lowered.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? lowered
            if let match = manifest.locales.first(where: { $0.lowercased() == base }) {
                return match
            }
        }
        return manifest.defaultLocale
    }
}
