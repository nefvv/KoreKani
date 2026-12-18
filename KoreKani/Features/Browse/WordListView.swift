import SwiftUI
import KoreanCore

/// The Wörter tab (T6.7, R7.1, R7.2). Shown inside `RootView`'s `NavigationStack`.
struct WordListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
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
        ScrollViewReader { proxy in
            List {
                ForEach(sections) { level in
                    if level.isUnlocked {
                        Section {
                            ForEach(level.items) { item in
                                NavigationLink(value: item.id) { BrowseRow(item: item) }
                            }
                        } header: {
                            Text("browse.level.header \(level.level) \(level.title)", tableName: "Browse")
                                .themedSecondary()
                                .id(level.level)
                        }.themedRows()
                    } else {
                        Section {
                            Label {
                                Text("browse.locked \(level.level) \(level.itemCount)", tableName: "Browse")
                            } icon: {
                                Image(systemName: "lock.fill")
                            }
                            .foregroundStyle(theme.secondaryText)
                        }
                        .id(level.level)
                        .themedRows()
                    }
                }
            }
            .themedList()
            .onAppear { openAtCurrentLevel(proxy) }
            .overlay {
                if sections.isEmpty { ContentUnavailableView.search(text: query) }
            }
            .navigationTitle("tab.words")
            .navigationDestination(for: String.self) { WordDetailView(itemID: $0) }
            .searchable(text: $query, prompt: Text("browse.search.prompt", tableName: "Browse"))
        }
    }

    /// Where the level header lands: a little below the top edge, so the transparent navigation
    /// bar of iOS 26 does not cover it (`.top` puts it under the bar).
    private static let landingAnchor = UnitPoint(x: 0.5, y: 0.14)

    /// R7.8: the first appearance after launch jumps to the highest unlocked level; later ones
    /// keep the position. A pre-filled search (previews) has no level sections to jump to.
    private func openAtCurrentLevel(_ proxy: ScrollViewProxy) {
        guard !model.didOpenWordList else { return }
        model.didOpenWordList = true
        guard query.isEmpty, let level = model.currentLevel, level > 1 else { return }
        Task { @MainActor in
            await Task.yield()
            proxy.scrollTo(level, anchor: Self.landingAnchor)
        }
    }
}

/// One word row: Korean, primary meaning, stage as icon + name in the group color. At
/// accessibility text sizes the stage moves below the word so nothing gets squeezed.
private struct BrowseRow: View {
    let item: ContentItem
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.theme) private var theme

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                KoreanText(item.korean, size: .body)
                Text(item.meaning(for: model.content.locale).primary)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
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
