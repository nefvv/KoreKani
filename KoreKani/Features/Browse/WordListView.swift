import SwiftUI
import KoreanCore

/// The Wörter tab (T6.7, R7.1, R7.2). Shown inside `RootView`'s `NavigationStack`.
struct WordListView: View {
    @Environment(AppModel.self) private var model
    @State private var query: String

    /// `query` pre-fills the search (previews); the tab uses `WordListView()`.
    init(query: String = "") {
        _query = State(initialValue: query)
    }

    var body: some View {
        let synonyms = Dictionary(model.states.map { ($0.itemID, $0.userSynonyms) }, uniquingKeysWith: { first, _ in first })
        let sections = WordListFilter.sections(
            model.wordBrowserLevels, query: query, locale: model.content.locale, synonyms: { synonyms[$0] ?? [] }
        )
        List {
            ForEach(sections) { level in
                if level.isUnlocked {
                    Section {
                        ForEach(level.items) { item in
                            NavigationLink(value: item.id) { BrowseRow(item: item) }
                        }
                    } header: {
                        Text("browse.level.header \(level.level) \(level.title)", tableName: "Browse")
                    }
                } else {
                    Section {
                        Label {
                            Text("browse.locked \(level.level) \(level.itemCount)", tableName: "Browse")
                        } icon: {
                            Image(systemName: "lock.fill")
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .overlay {
            if sections.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .navigationTitle("tab.words")
        .navigationDestination(for: String.self) { WordDetailView(itemID: $0) }
        .searchable(text: $query, prompt: Text("browse.search.prompt", tableName: "Browse"))
    }
}

/// One word row: Korean, primary meaning, stage as icon + name in the group color. At
/// accessibility text sizes the stage moves below the word so nothing gets squeezed.
private struct BrowseRow: View {
    let item: ContentItem
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                KoreanText(item.korean, size: .body)
                Text(item.meaning(for: model.content.locale).primary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
            if let state = model.state(for: item.id) {
                StageChip(stage: state.stage)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Levels") {
    NavigationStack { WordListView() }.environment(AppModel.nothingDue)
}

#Preview("Locked level, first launch") {
    NavigationStack { WordListView() }.environment(AppModel.firstLaunch)
}

#Preview("Everything learned") {
    NavigationStack { WordListView() }.environment(AppModel.everythingLearned)
}

#Preview("Search") {
    NavigationStack { WordListView(query: "danke") }.environment(AppModel.nothingDue)
}

#Preview("Accessibility size") {
    NavigationStack { WordListView() }
        .environment(AppModel.nothingDue)
        .dynamicTypeSize(.accessibility3)
}
#endif
