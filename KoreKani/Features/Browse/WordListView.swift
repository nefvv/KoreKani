import SwiftUI

/// The Wörter tab (T6.7). Shown inside `RootView`'s `NavigationStack`; own the
/// `navigationDestination` to `WordDetailView(itemID:)` here.
///
/// Must (R7.1, R7.2): one section per entry of `model.wordBrowserLevels` (unlocked: rows with
/// the Korean word via `KoreanText(size: .body)`, primary meaning
/// (`item.meaning(for: model.content.locale).primary`) and `StageChip` from `model.state(for:)`;
/// locked: one greyed row "Level 4 · 20 Wörter · gesperrt"), and a `.searchable` field matching
/// the Korean form or any German meaning, both sides through `GermanNormalizer.normalize`
/// (design §7.1).
struct WordListView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Text(verbatim: "WordListView")
            .navigationTitle("tab.words")
    }
}

#if DEBUG
#Preview {
    NavigationStack { WordListView() }.environment(AppModel.firstLaunch)
}
#endif
