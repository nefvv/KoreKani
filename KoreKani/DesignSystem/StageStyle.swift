import SwiftUI
import KoreanCore

/// UI names, SF Symbols and colors of the SRS stages (design §3). Everything that shows a stage
/// goes through here, so group, icon and color never drift apart (R11.5: icon + name, never
/// color alone).
extension Stage {
    /// "Keimling II", "Baum", … (strings in `Localizable.xcstrings`).
    var displayName: LocalizedStringResource {
        switch self {
        case .new: LocalizedStringResource("stage.name.0")
        case .seedling1: LocalizedStringResource("stage.name.1")
        case .seedling2: LocalizedStringResource("stage.name.2")
        case .seedling3: LocalizedStringResource("stage.name.3")
        case .seedling4: LocalizedStringResource("stage.name.4")
        case .plant1: LocalizedStringResource("stage.name.5")
        case .plant2: LocalizedStringResource("stage.name.6")
        case .tree: LocalizedStringResource("stage.name.7")
        case .blossom: LocalizedStringResource("stage.name.8")
        case .harvested: LocalizedStringResource("stage.name.9")
        }
    }

    var symbolName: String { group.symbolName }
    var color: Color { group.color }

    /// The style for a stored stage number (clamped to 0…9).
    init(stageNumber: Int) {
        self.init(clamping: stageNumber)
    }
}

extension StageGroup {
    /// "Neu", "Keimling", "Pflanze", "Baum", "Blüte", "Geerntet".
    var displayName: LocalizedStringResource {
        switch self {
        case .new: LocalizedStringResource("stage.group.new")
        case .seedling: LocalizedStringResource("stage.group.seedling")
        case .plant: LocalizedStringResource("stage.group.plant")
        case .tree: LocalizedStringResource("stage.group.tree")
        case .blossom: LocalizedStringResource("stage.group.blossom")
        case .harvested: LocalizedStringResource("stage.group.harvested")
        }
    }

    /// SF Symbol of the group (design §3).
    var symbolName: String {
        switch self {
        case .new: "sparkles"
        case .seedling: "leaf"
        case .plant: "leaf.fill"
        case .tree: "tree"
        case .blossom: "camera.macro"
        case .harvested: "basket"
        }
    }

    /// Group color: gray, mint, green, teal, pink, brown.
    var color: Color {
        switch self {
        case .new: .gray
        case .seedling: .mint
        case .plant: .green
        case .tree: .teal
        case .blossom: .pink
        case .harvested: .brown
        }
    }
}
