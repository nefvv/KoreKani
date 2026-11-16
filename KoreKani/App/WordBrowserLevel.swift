import Foundation
import KoreanCore

/// One section of the word browser (R7.1): an unlocked level with its items, or a locked level
/// shown as a single greyed row with its item count.
struct WordBrowserLevel: Identifiable, Sendable {
    let level: Int
    /// The level's title in the content locale (content data, not a UI string).
    let title: String
    let isUnlocked: Bool
    let itemCount: Int
    /// In content order. Empty for a locked level (R3.6).
    let items: [ContentItem]

    var id: Int { level }
}
