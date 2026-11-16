#if DEBUG
import KoreanCore

extension Question {
    /// A Meaning / multiple-choice question for 물 from the bundled content, for previews.
    static var previewMeaning: Question {
        let content = (try? ContentLoader.loadBundled(preferredLanguages: ["de"]))
        let item = content?.allItems.first { $0.id == "w.mul" } ?? content!.allItems[0]
        let others = content!.allItems.filter { $0.id != item.id }.prefix(3)
        let options = ([item] + others).map { ChoiceOption(itemID: $0.id, text: $0.meaning(for: "de").primary) }
        return Question(id: 1, item: item, facet: .meaning, mode: .multipleChoice, prompt: item.korean, options: options)
    }

    /// A Recall / syllable-tiles question for the same word.
    static var previewRecall: Question {
        let base = previewMeaning
        let tiles = Array(base.item.korean.enumerated()).map { Tile(id: $0.offset, syllable: $0.element) }
        return Question(id: 2, item: base.item, facet: .recall, mode: .syllableTiles, prompt: base.item.recallPrompt(for: "de"), tiles: tiles)
    }
}
#endif
