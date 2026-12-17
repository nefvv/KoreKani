import SwiftUI
import KoreanCore

/// A stage as icon + name in the group's color, e.g. "Keimling II" (R7.1, R5.10, R2.5).
struct StageChip: View {
    let stage: Stage
    @Environment(\.theme) private var theme

    init(stage: Stage) {
        self.stage = stage
    }

    /// For stored stage numbers (`ItemState.stage`, `ItemResult.stageAfter`).
    init(stage number: Int) {
        self.stage = Stage(stageNumber: number)
    }

    /// An `HStack`, not a `Label`: inside a `List` a `Label` gets the wide list icon column and
    /// moves the row separator to its title, so separators started at the chip.
    var body: some View {
        HStack(spacing: 4) {
            // Mint and pink text would be hard to read on light backgrounds: only the icon
            // carries the color, the name stays primary (R11.5, contrast).
            Image(systemName: stage.symbolName).foregroundStyle(theme.stageColor(stage.group))
                .accessibilityHidden(true)
            Text(stage.displayName).foregroundStyle(theme.text)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(theme.stageColor(stage.group).opacity(0.15), in: Capsule())
    }
}

/// A stage group as icon + name, optionally with a count (the Home row, R2.5). Only the icon is
/// decorative; the name and count are read by VoiceOver.
struct StageGroupLabel: View {
    let group: StageGroup
    @Environment(\.theme) private var theme

    var body: some View {
        Label {
            Text(group.displayName)
        } icon: {
            Image(systemName: group.symbolName).foregroundStyle(theme.stageColor(group))
        }
    }
}
