import Foundation
import KoreanCore

/// The search of the Wörter tab (R7.2, design §7.1). Pure logic, kept out of the view for tests.
enum WordListFilter {
    /// Whether `item` matches the search text: its Korean forms (normalized like Recall answers)
    /// or its primary or accepted German meanings or the user's own synonyms (normalized like
    /// Meaning answers) contain the normalized query. An empty query matches everything.
    static func matches(_ item: ContentItem, query: String, locale: String, synonyms: [String] = []) -> Bool {
        let german = GermanNormalizer.normalize(query)
        let korean = KoreanAnswerChecker.normalize(query)
        guard !german.isEmpty || !korean.isEmpty else { return true }
        if !korean.isEmpty,
           ([item.korean] + (item.acceptedKorean ?? [])).contains(where: { KoreanAnswerChecker.normalize($0).contains(korean) }) {
            return true
        }
        guard !german.isEmpty else { return false }
        let meaning = item.meaning(for: locale)
        return ([meaning.primary] + meaning.accepted + synonyms).contains {
            GermanNormalizer.normalize($0).contains(german)
        }
    }

    /// The sections to show. Without a query every level stays, locked ones included. With a
    /// query only unlocked levels with at least one match remain (locked levels have no items
    /// to search, R3.6). `synonyms` gives the user's own synonyms of an item.
    static func sections(
        _ levels: [WordBrowserLevel],
        query: String,
        locale: String,
        synonyms: (String) -> [String] = { _ in [] }
    ) -> [WordBrowserLevel] {
        let searching = !GermanNormalizer.normalize(query).isEmpty || !KoreanAnswerChecker.normalize(query).isEmpty
        guard searching else { return levels }
        return levels.compactMap { level in
            guard level.isUnlocked else { return nil }
            let items = level.items.filter {
                matches($0, query: query, locale: locale, synonyms: synonyms($0.id))
            }
            guard !items.isEmpty else { return nil }
            return WordBrowserLevel(
                level: level.level, title: level.title, isUnlocked: true, itemCount: level.itemCount, items: items
            )
        }
    }
}
