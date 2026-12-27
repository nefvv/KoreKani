import SwiftUI
import KoreanCore

/// The Wörter tab (T6.7, R7.1, R7.2, R7.8): a grid of level squares, and the search results as a
/// list while a search text is entered. Shown inside `RootView`'s `NavigationStack`.
struct WordListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query: String

    /// `query` pre-fills the search (previews); the tab uses `WordListView()`.
    init(query: String = "") {
        _query = State(initialValue: query)
    }

    private var isSearching: Bool {
        !GermanNormalizer.normalize(query).isEmpty || !KoreanAnswerChecker.normalize(query).isEmpty
    }

    var body: some View {
        // The grid stays in the tree under the results, so it keeps its scroll position.
        ZStack {
            grid
                .opacity(isSearching ? 0 : 1)
                .accessibilityHidden(isSearching)
            if isSearching { results }
        }
        .themedScreen()
        .navigationTitle("tab.words")
        .navigationDestination(for: String.self) { WordDetailView(itemID: $0) }
        .navigationDestination(for: BrowseLevelRoute.self) { WordLevelView(level: $0.level) }
        .searchable(text: $query, prompt: Text("browse.search.prompt", tableName: "Browse"))
    }

    // MARK: - Grid

    private var grid: some View {
        let tiles = BrowseGrid.tiles(
            model.wordBrowserLevels, stages: BrowseGrid.stages(model.states), currentLevel: model.currentLevel
        )
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: 8),
            count: BrowseGrid.columnCount(
                isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
                isLargestSizes: dynamicTypeSize >= .accessibility3,
                isLargeText: dynamicTypeSize >= .xLarge
            )
        )
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    legend(BrowseGrid.legendCounts(tiles))
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                        ForEach(BrowseGrid.sections(tiles)) { section in
                            Section {
                                ForEach(section.tiles) { tile in
                                    square(tile)
                                        .id(tile.level)
                                        // The marker reaches over the neighbours.
                                        .zIndex(tile.isCurrent ? 1 : 0)
                                }
                            } header: {
                                Text("browse.level.range \(section.first) \(section.last)", tableName: "Browse")
                                    .font(.headline)
                                    .foregroundStyle(theme.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.top, 6)
                                    .accessibilityAddTraits(.isHeader)
                            }
                        }
                    }
                }
                .padding()
            }
            .accessibilityIdentifier("words-grid")
            .onAppear { openAtCurrentLevel(proxy) }
        }
    }

    @ViewBuilder
    private func square(_ tile: BrowseLevelTile) -> some View {
        if tile.status == .locked {
            BrowseLevelTileView(tile: tile)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(tile.accessibilityText))
                .accessibilityIdentifier("level-tile-\(tile.level)")
        } else {
            NavigationLink(value: BrowseLevelRoute(level: tile.level)) {
                BrowseLevelTileView(tile: tile)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(tile.accessibilityText))
            .accessibilityIdentifier("level-tile-\(tile.level)")
        }
    }

    private func legend(_ counts: [BrowseLevelStatus: Int]) -> some View {
        let columns = [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 280 : 130), alignment: .leading)]
        return Card {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                ForEach(BrowseLevelStatus.allCases, id: \.self) { status in
                    Label {
                        legendText(status, count: counts[status] ?? 0)
                            .foregroundStyle(theme.text)
                    } icon: {
                        Image(systemName: status.symbolName)
                            .foregroundStyle(theme.browseStatusColor(status))
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func legendText(_ status: BrowseLevelStatus, count: Int) -> Text {
        switch status {
        case .locked: Text("browse.legend.locked \(count)", tableName: "Browse")
        case .inProgress: Text("browse.legend.inProgress \(count)", tableName: "Browse")
        case .done: Text("browse.legend.done \(count)", tableName: "Browse")
        case .harvested: Text("browse.legend.harvested \(count)", tableName: "Browse")
        }
    }

    /// R7.8: the first appearance after launch centres the current level; later ones keep the
    /// position.
    private func openAtCurrentLevel(_ proxy: ScrollViewProxy) {
        guard !model.didOpenWordList else { return }
        model.didOpenWordList = true
        guard !isSearching, let level = model.currentLevel, level > 1 else { return }
        Task { @MainActor in
            await Task.yield()
            proxy.scrollTo(level, anchor: .center)
        }
    }

    // MARK: - Search

    private var results: some View {
        let synonyms = Dictionary(model.states.map { ($0.itemID, $0.userSynonyms) }, uniquingKeysWith: { first, _ in first })
        let sections = WordListFilter.sections(
            model.wordBrowserLevels, query: query, locale: model.content.locale, synonyms: { synonyms[$0] ?? [] }
        )
        return List {
            ForEach(sections) { level in
                Section {
                    ForEach(level.items) { item in
                        NavigationLink(value: item.id) { BrowseRow(item: item) }
                    }
                } header: {
                    Text("browse.level.header \(level.level) \(level.title)", tableName: "Browse")
                        .themedSecondary()
                }
                .themedRows()
            }
        }
        .themedList()
        .overlay {
            if sections.isEmpty { ContentUnavailableView.search(text: query) }
        }
    }
}

#if DEBUG
/// Levels 1–3 harvested, 4–9 known, 10–13 half way.
@MainActor
private var browseMidProgress: AppModel {
    AppModel.preview { store, content, now in
        store.markLevelsKnown(through: 13, at: now)
        let states = content.levels.filter { (4...13).contains($0.level) }.flatMap { level in
            level.items.enumerated().map { index, item in
                let stage = level.level < 10 ? 5 : (index.isMultiple(of: 2) ? 6 : 2)
                return ItemState(
                    itemID: item.id, stage: stage, unlockedAt: now, startedAt: now,
                    nextReviewAt: now.addingTimeInterval(3600)
                )
            }
        }
        store.overwrite(states, at: now)
    }
}

#Preview("First launch") {
    NavigationStack { WordListView() }.environment(AppModel.firstLaunch)
}

#Preview("Mid progress") {
    NavigationStack { WordListView() }.environment(browseMidProgress)
}

#Preview("Everything learned") {
    NavigationStack { WordListView() }.environment(AppModel.everythingLearned)
}

#Preview("Search") {
    NavigationStack { WordListView(query: "danke") }.environment(AppModel.nothingDue)
}

#Preview("Accessibility size") {
    NavigationStack { WordListView() }
        .environment(browseMidProgress)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Pop, dark") {
    NavigationStack { WordListView() }
        .environment(browseMidProgress)
        .environment(\.theme, .pop)
        .preferredColorScheme(.dark)
}
#endif
