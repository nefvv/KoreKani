import Foundation

/// Turns stored states and content into the inputs of lessons and review sessions.
///
/// `states` is always what the store's `allStates()` returns: one state per item of an unlocked
/// level that exists in the content. An item without a state is locked (R3.6).
public enum SessionBuilder {
    /// The next lesson batch (R4.2): up to `batchSize` lesson-ready items (stage 0), ordered by
    /// level and then by their position in the content file.
    public static func lessonBatch(states: [ItemState], content: Content, batchSize: Int) -> [ContentItem] {
        guard batchSize > 0 else { return [] }
        let ready = states.filter(\.isLessonReady).compactMap { state in
            content.item(id: state.itemID).map { (item: $0, state: state) }
        }
        return Array(inContentOrder(ready, content: content).prefix(batchSize).map(\.item))
    }

    /// One entry per item that is due at `now` (R5.1), with its plan from `FacetPlanner`.
    /// In content order; the session shuffles. States whose item is missing from the content
    /// are skipped.
    public static func reviewEntries(
        states: [ItemState],
        content: Content,
        now: Date,
        koreanKeyboardAvailable: Bool,
        preferTiles: Bool
    ) -> [ReviewEntry] {
        let plan = { (stage: Int) in
            FacetPlanner.plan(stage: stage, koreanKeyboardAvailable: koreanKeyboardAvailable, preferTiles: preferTiles)
        }
        let due = states.filter { $0.isDue(at: now) }.compactMap { state in
            content.item(id: state.itemID).map { (item: $0, state: state) }
        }
        return inContentOrder(due, content: content).map {
            ReviewEntry(item: $0.item, state: $0.state, plan: plan($0.state.stage))
        }
    }

    /// The quiz context for the given states: the content's locale, every content item that has
    /// a state (in content order), and the stage of each.
    public static func context(states: [ItemState], content: Content) -> QuizContext {
        let stages = Dictionary(states.map { ($0.itemID, $0.stage) }, uniquingKeysWith: { _, last in last })
        let items = content.allItems.filter { stages[$0.id] != nil }
        return QuizContext(locale: content.locale, unlockedItems: items, stages: stages.filter { content.contains(itemID: $0.key) })
    }

    private static func inContentOrder(
        _ pairs: [(item: ContentItem, state: ItemState)],
        content: Content
    ) -> [(item: ContentItem, state: ItemState)] {
        pairs.sorted {
            guard let a = content.position(ofItem: $0.item.id), let b = content.position(ofItem: $1.item.id) else { return false }
            return a < b
        }
    }
}
