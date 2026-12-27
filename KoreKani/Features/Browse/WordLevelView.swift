import SwiftUI
import KoreanCore

/// Pushed from a square of the grid. Its own type, because words already navigate by `String`.
struct BrowseLevelRoute: Hashable {
    let level: Int
}

/// The words of one level (R7.1): title, status and progress, then the rows.
struct WordLevelView: View {
    let level: Int
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let levels = model.wordBrowserLevels.filter { $0.level == level }
        let tile = BrowseGrid.tiles(levels, stages: BrowseGrid.stages(model.states), currentLevel: model.currentLevel).first
        List {
            if let tile, let browserLevel = levels.first {
                Section {
                    header(tile)
                }
                .themedRows()
                Section {
                    ForEach(browserLevel.items) { item in
                        NavigationLink(value: item.id) { BrowseRow(item: item) }
                    }
                }
                .themedRows()
            }
        }
        .themedList()
        .navigationTitle(Text("browse.level.title \(level)", tableName: "Browse"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ tile: BrowseLevelTile) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tile.title)
                .font(.headline)
                .foregroundStyle(theme.text)
            Label {
                Text(tile.status.displayName).foregroundStyle(theme.text)
            } icon: {
                Image(systemName: tile.status.symbolName)
                    .foregroundStyle(theme.browseStatusColor(tile.status))
            }
            Text("browse.tile.known \(tile.known) \(tile.total)", tableName: "Browse")
                .font(.subheadline)
                .foregroundStyle(theme.secondaryText)
            ThemeProgressBar(fraction: tile.knownFraction, height: 8)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Level") {
    NavigationStack {
        WordLevelView(level: 1)
            .navigationDestination(for: String.self) { WordDetailView(itemID: $0) }
    }
    .environment(AppModel.nothingDue)
}
#endif
