/// One syllable tile. The UI selects and removes tiles by `id`, never by character, because a
/// word can contain the same syllable twice (바나나 has two 나 tiles).
public struct Tile: Sendable, Equatable, Hashable, Identifiable {
    public let id: Int
    public let syllable: Character

    public init(id: Int, syllable: Character) {
        self.id = id
        self.syllable = syllable
    }
}

/// Builds the tiles of a syllable-tile Recall question (design §5).
public enum TileGenerator {
    /// Tiles = the target's syllables with their multiplicity + distractor syllables, shuffled
    /// with `rng`. Spaces in the Korean form are dropped and not counted.
    ///
    /// - Total: `max(4, syllableCount + 3)`; fewer only when too few distractors exist.
    /// - Distractor syllables come from the Korean forms of the other `unlockedItems`, are not
    ///   contained in the target, and are distinct from each other. Syllables that share the
    ///   initial or the medial jamo with a target syllable are preferred, then any.
    /// - Tile ids are unique within the result (0, 1, 2, …).
    public static func tiles<R: RandomNumberGenerator>(
        for target: ContentItem,
        unlockedItems: [ContentItem],
        using rng: inout R
    ) -> [Tile] {
        let targetSyllables = Hangul.syllables(target.korean)
        let wanted = max(4, targetSyllables.count + 3) - targetSyllables.count
        let targetSet = Set(targetSyllables)
        let targetJamo = targetSyllables.compactMap(Hangul.decompose)
        let initials = Set(targetJamo.map(\.initial))
        let medials = Set(targetJamo.map(\.medial))

        var seen = targetSet
        var similar: [Character] = []
        var others: [Character] = []
        for item in unlockedItems where item.id != target.id {
            for syllable in Hangul.syllables(item.korean) where seen.insert(syllable).inserted {
                let jamo = Hangul.decompose(syllable)
                let isSimilar = jamo.map { initials.contains($0.initial) || medials.contains($0.medial) } ?? false
                if isSimilar { similar.append(syllable) } else { others.append(syllable) }
            }
        }
        similar.shuffle(using: &rng)
        others.shuffle(using: &rng)

        var syllables = targetSyllables + (similar + others).prefix(wanted)
        syllables.shuffle(using: &rng)
        return syllables.enumerated().map { Tile(id: $0.offset, syllable: $0.element) }
    }

    /// The answer a row of placed tiles stands for: their syllables joined together.
    public static func answer(from tiles: [Tile]) -> String {
        String(tiles.map(\.syllable))
    }
}
