import KoreanCore
import SwiftUI

/// "So funktioniert KoreKani" (R33): the idea behind the growing pauses, what every stage means, and what
/// right and wrong answers do. The pauses in the texts are the ones of `Stage.intervalHours`.
struct SystemGuideView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Form {
            section(Text("settings.guide.idea.header", tableName: "Settings")) {
                Text("settings.guide.idea.forget", tableName: "Settings")
                Text("settings.guide.idea.srs", tableName: "Settings")
            }
            Section {
                ForEach(StageGroup.allCases, id: \.self) { group in stageRow(group) }
            } header: {
                Text("settings.guide.stages.header", tableName: "Settings").themedSecondary()
            } footer: {
                Text("settings.guide.stages.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            section(Text("settings.guide.answers.header", tableName: "Settings")) {
                answerRow(Text("settings.guide.answers.right", tableName: "Settings"), symbol: "checkmark.circle.fill", color: theme.success)
                answerRow(Text("settings.guide.answers.wrong", tableName: "Settings"), symbol: "xmark.circle.fill", color: theme.error)
            }
            section(Text("settings.guide.levels.header", tableName: "Settings")) {
                Text("settings.guide.levels", tableName: "Settings")
            }
            section(Text("settings.guide.known.header", tableName: "Settings")) {
                Text("settings.guide.known.words", tableName: "Settings")
                Text("settings.guide.known.levels", tableName: "Settings")
            }
            section(Text("settings.guide.day.header", tableName: "Settings")) {
                Text("settings.guide.day", tableName: "Settings")
            }
        }
        .themedList()
        .navigationTitle(Text("settings.guide", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("system-guide")
    }

    private func section(_ header: Text, @ViewBuilder content: () -> some View) -> some View {
        Section(content: content, header: { header.themedSecondary() }).themedRows()
    }

    private func stageRow(_ group: StageGroup) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            SettingsIcon(symbol: group.symbolName, color: theme.stageColor(group))
            VStack(alignment: .leading, spacing: 2) {
                Text(group.guideTitle).font(.headline)
                Text(group.guideText)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func answerRow(_ text: Text, symbol: String, color: Color) -> some View {
        Label { text } icon: { Image(systemName: symbol).foregroundStyle(color) }
            .accessibilityElement(children: .combine)
    }
}

private extension StageGroup {
    /// "Keimling I bis IV" where a group has several stages.
    var guideTitle: LocalizedStringResource {
        switch self {
        case .seedling: LocalizedStringResource("settings.guide.stage.seedling.title", table: "Settings")
        case .plant: LocalizedStringResource("settings.guide.stage.plant.title", table: "Settings")
        case .new, .tree, .blossom, .harvested: displayName
        }
    }

    var guideText: LocalizedStringResource {
        switch self {
        case .new: LocalizedStringResource("settings.guide.stage.new", table: "Settings")
        case .seedling: LocalizedStringResource("settings.guide.stage.seedling", table: "Settings")
        case .plant: LocalizedStringResource("settings.guide.stage.plant", table: "Settings")
        case .tree: LocalizedStringResource("settings.guide.stage.tree", table: "Settings")
        case .blossom: LocalizedStringResource("settings.guide.stage.blossom", table: "Settings")
        case .harvested: LocalizedStringResource("settings.guide.stage.harvested", table: "Settings")
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { SystemGuideView() }.appEnvironment(AppModel.nothingDue)
}
#endif
