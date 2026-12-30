#if DEBUG
import KoreanCore

extension Question {
    /// Meaning, typed in German.
    static var previewTypingGerman: Question {
        let base = previewMeaning
        return Question(id: 3, item: base.item, facet: .meaning, mode: .typingGerman, prompt: base.item.korean)
    }

    /// Recall, typed in Korean.
    static var previewTypingKorean: Question {
        let base = previewRecall
        return Question(id: 4, item: base.item, facet: .recall, mode: .typingKorean, prompt: base.prompt)
    }

    /// Recall with the example sentence as a gap (R28).
    static var previewCloze: Question {
        let content = try? ContentLoader.loadBundled(preferredLanguages: ["de"])
        for item in content?.allItems ?? [] {
            if let cloze = ClozeSentence.make(from: item, locale: "de"), cloze.isDictionaryForm {
                return Question(id: 6, item: item, facet: .recall, mode: .typingKorean, prompt: item.recallPrompt(for: "de"), cloze: cloze)
            }
        }
        return previewTypingKorean
    }

    /// Recall of a one-syllable word as pick-1-of-4 tiles.
    static var previewRecallSingle: Question {
        let content = try? ContentLoader.loadBundled(preferredLanguages: ["de"])
        let items = content?.allItems ?? []
        let item = items.first { Hangul.syllables($0.korean).count == 1 } ?? items[0]
        let tiles = ([item.korean.first!] + items.filter { $0.id != item.id }.compactMap { $0.korean.first }.filter { $0 != item.korean.first }.prefix(3))
            .enumerated().map { Tile(id: $0.offset, syllable: $0.element) }
        return Question(id: 5, item: item, facet: .recall, mode: .syllableTiles, prompt: item.recallPrompt(for: "de"), tiles: tiles)
    }
}
#endif
