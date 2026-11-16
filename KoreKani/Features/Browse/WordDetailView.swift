import SwiftUI

/// The detail of one word (T6.7), pushed from `WordListView`.
///
/// Must (R7.3–R7.5): the lesson-card content via the shared `WordCard(item:locale:)`,
/// `StageChip`, next review date and time (`state.nextReviewAt`, absolute date and time – no
/// relative formats, they read the system clock), correct/wrong counts (`correctResults`,
/// `incorrectResults`) from `model.state(for:)`, editable user synonyms (add/remove,
/// `model.updateSynonyms`) and note (`model.updateNote`), and at stage 9 "Wieder lernen" with one
/// confirmation (`model.relearn(itemID:)`). A locked item (`state(for:)` nil) cannot be opened.
struct WordDetailView: View {
    let itemID: String
    @Environment(AppModel.self) private var model

    var body: some View {
        Text(verbatim: itemID)
    }
}

#if DEBUG
#Preview {
    let model = AppModel.firstLaunch
    return NavigationStack { WordDetailView(itemID: model.content.allItems[0].id) }.environment(model)
}
#endif
