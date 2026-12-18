import SwiftUI
import KoreanCore

/// "Vorwissen" (R13, R14.1): for learners who already know Korean words. Reached only from its
/// own Settings section, so beginners don't come across it on the way (R13.1).
struct KnownWordsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.startSession) private var startSession
    @Environment(\.theme) private var theme

    var body: some View {
        List {
            Section {
                Text("settings.known.explanation", tableName: "Settings")
                    .foregroundStyle(theme.secondaryText)
            }.themedRows()
            Section {
                Button { startSession(.placement) } label: {
                    Label {
                        Text("settings.known.placement", tableName: "Settings")
                    } icon: {
                        Image(systemName: "checklist")
                    }
                }
            } footer: {
                Text("settings.known.placement.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                ForEach(model.content.levels, id: \.level) { level in
                    NavigationLink {
                        KnownLevelView(level: level.level)
                    } label: {
                        levelRow(level)
                    }
                }
            } header: {
                Text("settings.known.levels", tableName: "Settings").themedSecondary()
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("settings.known", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func levelRow(_ level: Level) -> some View {
        let harvested = model.harvestedCount(level: level.level)
        return VStack(alignment: .leading, spacing: 2) {
            Text("settings.known.level \(level.level) \(level.title(for: model.content.locale))", tableName: "Settings")
            Text("settings.known.harvested \(harvested) \(level.items.count)", tableName: "Settings")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One level of "Vorwissen": skip levels 1…n (R13.3) or single words (R13.4).
struct KnownLevelView: View {
    let level: Int

    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var confirmingSkip = false

    var body: some View {
        let levelModel = model.content.level(number: level)
        let isUnlocked = model.unlockedLevels.contains(level)
        let harvestedThrough = model.content.levels.filter { $0.level <= level }.reduce(0) { $0 + model.harvestedCount(level: $1.level) }
        let nothingToSkip = harvestedThrough == model.wordCount(throughLevel: level)
        List {
            Section {
                Button {
                    confirmingSkip = true
                } label: {
                    skipTitle
                }
                .disabled(nothingToSkip)
            } footer: {
                if !isUnlocked {
                    Text("settings.known.locked", tableName: "Settings").themedSecondary()
                }
            }.themedRows()
            Section {
                ForEach(levelModel?.items ?? []) { item in
                    wordRow(item, isUnlocked: isUnlocked)
                }
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("settings.known.levelTitle \(level)", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(skipTitle, isPresented: $confirmingSkip) {
            Button(role: .cancel) {} label: { Text("common.cancel") }
            Button {
                model.markLevelsKnown(through: level)
            } label: {
                Text("settings.known.skip.confirm", tableName: "Settings")
            }
        } message: {
            Text("settings.known.skip.message \(model.wordCount(throughLevel: level))", tableName: "Settings")
        }
    }

    private var skipTitle: Text {
        level == 1
            ? Text("settings.known.skip.first", tableName: "Settings")
            : Text("settings.known.skip \(level)", tableName: "Settings")
    }

    private func wordRow(_ item: ContentItem, isUnlocked: Bool) -> some View {
        let state = model.state(for: item.id)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                KoreanText(item.korean, size: .headline)
                Text(item.meaning(for: model.content.locale).primary)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
            }
            Spacer(minLength: 8)
            if let state, state.isHarvested {
                StageChip(stage: 9)
            } else if isUnlocked, state != nil {
                Button {
                    model.markKnown(itemID: item.id)
                } label: {
                    Text("settings.known.word", tableName: "Settings")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }
}

#if DEBUG
#Preview("Vorwissen") {
    NavigationStack { KnownWordsView() }.environment(AppModel.reviewsAndLessons)
}

#Preview("Level") {
    NavigationStack { KnownLevelView(level: 1) }.environment(AppModel.reviewsAndLessons)
}
#endif
