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
        preferTiles: Bool,
        preferTyping: Bool = false,
        typeMeaning: Bool = false
    ) -> [ReviewEntry] {
        let plan = { (stage: Int) in
            FacetPlanner.plan(
                stage: stage,
                koreanKeyboardAvailable: koreanKeyboardAvailable,
                preferTiles: preferTiles,
                preferTyping: preferTyping,
                typeMeaning: typeMeaning
            )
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

/// The practice sets of R15.1.
public enum PracticeKind: String, Sendable, CaseIterable {
    /// Words whose lesson was passed in the last 7 days and that are still in review.
    case recentLessons
    /// Words at stage 9, skipped ones included.
    case harvested
    /// Words that are often answered wrong (R26), see `ItemState.isDifficult`.
    case difficult
}

extension SessionBuilder {
    /// How far back "Letzte Lektionen" reaches (R15.1).
    public static let recentLessonWindow: TimeInterval = 7 * 86_400

    /// Default size of a practice session (R15.2).
    public static let practiceLimit = 20

    /// The states a practice session of `kind` draws from (R15.1), in the order given.
    public static func practiceCandidates(kind: PracticeKind, states: [ItemState], now: Date) -> [ItemState] {
        switch kind {
        case .recentLessons:
            let since = now.addingTimeInterval(-recentLessonWindow)
            return states.filter { state in
                guard state.isInReview, let started = state.startedAt else { return false }
                return started >= since
            }
        case .harvested:
            return states.filter(\.isHarvested)
        case .difficult:
            return difficultStates(states)
        }
    }

    /// The difficult words (R26.1), the most wrong answers first; ties keep the given order.
    public static func difficultStates(_ states: [ItemState]) -> [ItemState] {
        states.filter(\.isDifficult).enumerated().sorted { a, b in
            if a.element.incorrectResults != b.element.incorrectResults {
                return a.element.incorrectResults > b.element.incorrectResults
            }
            if a.element.correctResults != b.element.correctResults {
                return a.element.correctResults < b.element.correctResults
            }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// Up to `limit` practice entries chosen with `rng` (R15.2, design §11), each with the
    /// review plan of its stage; harvested words use the stage 8 plan. Results of a practice
    /// session are never saved, so `state` only provides the user synonyms.
    public static func practiceEntries<R: RandomNumberGenerator>(
        kind: PracticeKind,
        states: [ItemState],
        content: Content,
        now: Date,
        koreanKeyboardAvailable: Bool,
        preferTiles: Bool,
        preferTyping: Bool = false,
        typeMeaning: Bool = false,
        limit: Int = practiceLimit,
        using rng: inout R
    ) -> [ReviewEntry] {
        var candidates = practiceCandidates(kind: kind, states: states, now: now).compactMap { state in
            content.item(id: state.itemID).map { (item: $0, state: state) }
        }
        candidates.shuffle(using: &rng)
        return candidates.prefix(max(0, limit)).map { pair in
            let plan = FacetPlanner.plan(
                stage: min(pair.state.stage, 8),
                koreanKeyboardAvailable: koreanKeyboardAvailable,
                preferTiles: preferTiles,
                preferTyping: preferTyping,
                typeMeaning: typeMeaning
            )
            return ReviewEntry(item: pair.item, state: pair.state, plan: plan)
        }
    }
}
