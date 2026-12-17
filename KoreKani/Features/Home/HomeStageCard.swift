import SwiftUI
import KoreanCore

/// The stage-group rows of Home (R2.5): icon + name + count per group. Keimling and Pflanze span
/// several stages and expand on tap to the count per stage (owner request, 2026-11-16); Neu,
/// Baum, Blüte and Geerntet are one stage each and stay plain rows. The expansion is local state,
/// not persisted.
struct HomeStageCard: View {
    let groupCounts: [StageGroup: Int]
    /// Items per stage number 0…9 (`HomeSummary.stageCounts`).
    let stageCounts: [Int: Int]
    @State private var expanded: Set<StageGroup>
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var chevronWidth = 16

    init(groupCounts: [StageGroup: Int], stageCounts: [Int: Int], initiallyExpanded: Set<StageGroup> = []) {
        self.groupCounts = groupCounts
        self.stageCounts = stageCounts
        _expanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(StageGroup.allCases, id: \.self) { group in
                    if Self.isExpandable(group) {
                        expandableRow(group)
                    } else {
                        row(group, chevron: nil)
                            .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    /// Groups that span more than one stage.
    static func isExpandable(_ group: StageGroup) -> Bool { group.stages.count > 1 }

    private func count(_ value: Int?) -> some View {
        Text(verbatim: String(value ?? 0)).monospacedDigit().foregroundStyle(theme.text)
    }

    /// `chevron`: nil = no chevron but the same trailing space, so the counts line up.
    private func row(_ group: StageGroup, chevron: String?) -> some View {
        HStack {
            StageGroupLabel(group: group)
            Spacer()
            count(groupCounts[group])
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .background(theme.stageColor(group).opacity(0.18), in: Capsule())
            Image(systemName: chevron ?? "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(theme.secondaryText)
                .frame(width: chevronWidth)
                .opacity(chevron == nil ? 0 : 1)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    private func expandableRow(_ group: StageGroup) -> some View {
        let isOpen = expanded.contains(group)
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(reduceMotion ? nil : .default) {
                    if isOpen { expanded.remove(group) } else { expanded.insert(group) }
                }
            } label: {
                row(group, chevron: isOpen ? "chevron.down" : "chevron.right")
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(isOpen ? Text("home.stages.expanded", tableName: "Home") : Text("home.stages.collapsed", tableName: "Home"))
            .accessibilityHint(Text("home.stages.hint", tableName: "Home"))
            if isOpen {
                ForEach(Array(group.stages), id: \.self) { number in
                    stageRow(number)
                }
            }
        }
    }

    private func stageRow(_ number: Int) -> some View {
        let stage = Stage(stageNumber: number)
        return HStack {
            Label {
                Text(stage.displayName)
            } icon: {
                Image(systemName: stage.symbolName).foregroundStyle(theme.stageColor(stage.group))
            }
            .font(.subheadline)
            Spacer()
            count(stageCounts[number])
                .font(.subheadline)
            Color.clear.frame(width: chevronWidth, height: 1)
        }
        .padding(.leading, 28)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Stage groups, collapsed") {
    HomeStageCard(groupCounts: previewGroups, stageCounts: previewStages).padding().themedScreen()
}

#Preview("Stage groups, expanded") {
    HomeStageCard(groupCounts: previewGroups, stageCounts: previewStages, initiallyExpanded: [.seedling, .plant]).padding().themedScreen()
}

#Preview("Stage groups, expanded, Pop") {
    HomeStageCard(groupCounts: previewGroups, stageCounts: previewStages, initiallyExpanded: [.seedling])
        .padding().themedScreen().environment(\.theme, .pop)
}

#Preview("Stage groups, expanded, dark, large text") {
    HomeStageCard(groupCounts: previewGroups, stageCounts: previewStages, initiallyExpanded: [.seedling, .plant])
        .padding().themedScreen().preferredColorScheme(.dark).dynamicTypeSize(.accessibility2)
}

private let previewStages: [Int: Int] = [0: 12, 1: 4, 2: 3, 3: 2, 4: 1, 5: 5, 6: 2, 7: 3, 8: 1, 9: 6]
private let previewGroups: [StageGroup: Int] = [.new: 12, .seedling: 10, .plant: 7, .tree: 3, .blossom: 1, .harvested: 6]
#endif
