import SwiftUI
import KoreanCore

/// "Schwierige Wörter" on "Fortschritt" (R26.2): the most missed words, a way to all of them and
/// a practice session with just these.
struct StatsDifficultCard: View {
    static let shownWords = 5

    @Environment(AppModel.self) private var model
    @Environment(\.startSession) private var startSession
    @Environment(\.theme) private var theme

    var body: some View {
        let words = model.difficultWords
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("stats.difficult.title", tableName: "Stats").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                if words.isEmpty {
                    Text("stats.difficult.empty", tableName: "Stats").foregroundStyle(theme.secondaryText)
                } else {
                    ForEach(words.prefix(Self.shownWords)) { state in
                        StatsDifficultLink(state: state)
                        Divider()
                    }
                    if words.count > Self.shownWords {
                        NavigationLink {
                            StatsDifficultView()
                        } label: {
                            Text("stats.difficult.all \(words.count)", tableName: "Stats")
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .foregroundStyle(theme.tint)
                        .accessibilityIdentifier("difficult-all")
                    }
                    if !model.isOnVacation {
                        Button { startSession(.practiceDifficult) } label: {
                            Text("stats.difficult.practice", tableName: "Stats")
                        }
                        .secondaryButtonStyle()
                        .accessibilityIdentifier("difficult-practice")
                    }
                }
            }
        }
    }
}

/// All difficult words (R26.2).
struct StatsDifficultView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                ForEach(model.difficultWords) { state in
                    NavigationLink {
                        WordDetailView(itemID: state.itemID)
                    } label: {
                        StatsDifficultRow(state: state)
                    }
                }
            } footer: {
                Text("stats.difficult.footer", tableName: "Stats").themedSecondary()
            }
            .themedRows()
        }
        .themedList()
        .navigationTitle(Text("stats.difficult.title", tableName: "Stats"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A row outside a `List`: it needs its own chevron and tap area.
private struct StatsDifficultLink: View {
    let state: ItemState
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationLink {
            WordDetailView(itemID: state.itemID)
        } label: {
            HStack(spacing: 8) {
                StatsDifficultRow(state: state)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.secondaryText)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The word, its meaning and how often it was wrong. Stacked at accessibility text sizes.
private struct StatsDifficultRow: View {
    let state: ItemState
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.theme) private var theme

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            if let item = model.item(for: state.itemID) {
                VStack(alignment: .leading, spacing: 2) {
                    KoreanText(item.korean, size: .body)
                    Text(item.meaning(for: model.content.locale).primary)
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            Text("stats.difficult.wrong \(state.incorrectResults)", tableName: "Stats")
                .font(.subheadline)
                .foregroundStyle(theme.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Difficult words") {
    let model = AppModel.preview { store, content, now in
        store.overwrite(content.levels[0].items.prefix(8).enumerated().map { index, item in
            ItemState(
                itemID: item.id, stage: 3, unlockedAt: now, startedAt: now, nextReviewAt: now.addingTimeInterval(7200),
                correctResults: 2, incorrectResults: 2 + index % 4
            )
        }, at: now)
    }
    return NavigationStack { ScrollView { StatsDifficultCard().padding() }.themedScreen() }.appEnvironment(model)
}

#Preview("None yet") {
    ScrollView { StatsDifficultCard().padding() }.themedScreen().appEnvironment(AppModel.firstLaunch)
}
#endif
