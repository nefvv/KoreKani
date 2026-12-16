/// One option of a multiple-choice question.
public struct ChoiceOption: Sendable, Equatable, Identifiable {
    /// The item this option stands for. Choosing the option answers with this ID.
    public let itemID: String
    /// The item's primary meaning.
    public let text: String

    public var id: String { itemID }

    public init(itemID: String, text: String) {
        self.itemID = itemID
        self.text = text
    }
}

/// Builds the options of a multiple-choice Meaning question (design §5).
public enum DistractorPicker {
    /// The correct option plus up to 3 distractors, shuffled with `rng`.
    ///
    /// Distractor candidates are items of the same `kind` as the target among `unlockedItems`,
    /// tried in this order until 3 are found:
    ///
    /// 1. items already started (stage ≥ 1) or in `lessonBatch`, with the same `wordClass`,
    /// 2. the same pool with any word class,
    /// 3. items not yet started (stage 0).
    ///
    /// Never offered: the target itself, a candidate whose meaning keys overlap with the
    /// target's (나 against 저), and a candidate whose primary meaning reads the same as an
    /// option already chosen. With too few candidates the result has fewer than 4 options.
    ///
    /// - Parameters:
    ///   - unlockedItems: all items of unlocked levels (R3.6). May contain the target.
    ///   - stages: current stage per item ID; a missing ID counts as stage 0.
    ///   - lessonBatch: IDs of the items of the running lesson, empty in reviews.
    ///   - meaningKeys: precomputed meaning keys by item ID (`QuizContext.meaningKeys`); missing
    ///     ones are computed.
    public static func options<R: RandomNumberGenerator>(
        for target: ContentItem,
        unlockedItems: [ContentItem],
        stages: [String: Int],
        lessonBatch: Set<String> = [],
        locale: String,
        meaningKeys: [String: Set<String>] = [:],
        using rng: inout R
    ) -> [ChoiceOption] {
        let keys = { (item: ContentItem) in meaningKeys[item.id] ?? GermanNormalizer.meaningKeys(item, locale: locale) }
        let correct = option(for: target, locale: locale)
        var chosen = [correct]
        var readTexts: Set<String> = [GermanNormalizer.normalize(correct.text)]
        let targetKeys = keys(target)

        let candidates = unlockedItems.filter {
            $0.id != target.id
                && $0.kind == target.kind
                && keys($0).isDisjoint(with: targetKeys)
        }
        let isStarted = { (item: ContentItem) in (stages[item.id] ?? 0) >= 1 || lessonBatch.contains(item.id) }
        let pool = candidates.filter(isStarted)
        let tiers = [
            pool.filter { $0.wordClass == target.wordClass },
            pool,
            candidates.filter { (stages[$0.id] ?? 0) == 0 },
        ]

        for var tier in tiers where chosen.count < distractorCount + 1 {
            tier.shuffle(using: &rng)
            for candidate in tier where chosen.count < distractorCount + 1 {
                let candidateOption = option(for: candidate, locale: locale)
                guard !chosen.contains(where: { $0.itemID == candidate.id }),
                      readTexts.insert(GermanNormalizer.normalize(candidateOption.text)).inserted
                else { continue }
                chosen.append(candidateOption)
            }
        }
        chosen.shuffle(using: &rng)
        return chosen
    }

    private static let distractorCount = 3

    private static func option(for item: ContentItem, locale: String) -> ChoiceOption {
        ChoiceOption(itemID: item.id, text: item.meaning(for: locale).primary)
    }
}
