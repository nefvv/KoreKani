import SwiftUI
import KoreanCore

/// A stage as icon + name in the group's color, e.g. "Keimling II" (R7.1, R5.10, R2.5).
struct StageChip: View {
    let stage: Stage

    init(stage: Stage) {
        self.stage = stage
    }

    /// For stored stage numbers (`ItemState.stage`, `ItemResult.stageAfter`).
    init(stage number: Int) {
        self.stage = Stage(stageNumber: number)
    }

    var body: some View {
        Label {
            Text(stage.displayName).foregroundStyle(.primary)
        } icon: {
            // Mint and pink text would be hard to read on light backgrounds: only the icon
            // carries the color, the name stays primary (R11.5, contrast).
            Image(systemName: stage.symbolName).foregroundStyle(stage.color)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(stage.color.opacity(0.15), in: Capsule())
    }
}

/// A stage group as icon + name, optionally with a count (the Home row, R2.5). Only the icon is
/// decorative; the name and count are read by VoiceOver.
struct StageGroupLabel: View {
    let group: StageGroup

    var body: some View {
        Label {
            Text(group.displayName)
        } icon: {
            Image(systemName: group.symbolName).foregroundStyle(group.color)
        }
    }
}
