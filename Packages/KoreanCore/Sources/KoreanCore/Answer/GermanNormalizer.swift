import Foundation

/// Expansion and normalization of German answers, and meaning keys (design §7.1).
public enum GermanNormalizer {
    /// Normalization, applied to the learner's input and to every expanded accepted answer:
    ///
    /// 1. NFC, trim, collapse inner whitespace, lowercase using the `de` locale
    /// 2. remove the punctuation `. , ! ? ; : " ' ( )`
    /// 3. `ß → ss`, `ä → ae`, `ö → oe`, `ü → ue`
    /// 4. strip one leading article (`der die das den dem des ein eine einen einem einer`) or
    ///    `zu ` – only if at least one more word follows, so "ein" alone stays "ein".
    ///
    /// The result has no leading, trailing or double spaces.
    public static func normalize(_ string: String) -> String {
        var text = string.precomposedStringWithCanonicalMapping.lowercased(with: Locale(identifier: "de"))
        text.removeAll { punctuation.contains($0) }
        for (from, to) in transliterations {
            text = text.replacingOccurrences(of: from, with: to)
        }
        var words = collapseWhitespace(text)
        if words.count >= 2, leadingWords.contains(words[0]) {
            words.removeFirst()
        }
        return words.joined(separator: " ")
    }

    /// Expansion, applied to accepted answers, the primary meaning and user synonyms only, before
    /// normalization: an answer with a parenthetical part becomes two variants, one without it
    /// and one with it inlined. "ich (höflich)" → ["ich", "ich höflich"]. An answer without
    /// parentheses is returned as its only variant. Variants are trimmed, never empty, and
    /// not repeated.
    public static func expand(_ answer: String) -> [String] {
        let candidates = hasBalancedParentheses(answer)
            ? [removingParentheticalParts(from: answer), answer.filter { $0 != "(" && $0 != ")" }]
            : [answer]
        var variants: [String] = []
        for candidate in candidates {
            let variant = collapseWhitespace(candidate).joined(separator: " ")
            if !variant.isEmpty, !variants.contains(variant) {
                variants.append(variant)
            }
        }
        return variants
    }

    /// Expansion, then normalization. "Reis (gekocht)" → {"reis", "reis gekocht"}.
    /// Empty results are left out.
    public static func keys(forAnswer answer: String) -> Set<String> {
        Set(expand(answer).map(normalize).filter { !$0.isEmpty })
    }

    /// The meaning keys of an item: `keys(forAnswer:)` of `primary` and every `accepted` entry.
    /// User synonyms are not part of it.
    public static func meaningKeys(_ item: ContentItem, locale: String) -> Set<String> {
        let meaning = item.meaning(for: locale)
        return ([meaning.primary] + meaning.accepted).reduce(into: Set<String>()) {
            $0.formUnion(keys(forAnswer: $1))
        }
    }

    /// Two items overlap when their meaning keys intersect: 저 {ich, ich hoeflich} and
    /// 나 {ich, ich informell} overlap on "ich". This one definition is used by the
    /// `DistractorPicker`, the `KoreanAnswerChecker` and validator rules V7 and V8.
    public static func meaningsOverlap(_ a: ContentItem, _ b: ContentItem, locale: String) -> Bool {
        !meaningKeys(a, locale: locale).isDisjoint(with: meaningKeys(b, locale: locale))
    }

    private static let punctuation: Set<Character> = [".", ",", "!", "?", ";", ":", "\"", "'", "(", ")"]
    private static let transliterations = [("ß", "ss"), ("ä", "ae"), ("ö", "oe"), ("ü", "ue")]
    private static let leadingWords: Set<String> = [
        "der", "die", "das", "den", "dem", "des", "ein", "eine", "einen", "einem", "einer", "zu",
    ]

    private static func collapseWhitespace(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Parentheses are balanced when they never close before opening and all are closed at the end.
    private static func hasBalancedParentheses(_ text: String) -> Bool {
        var depth = 0
        for character in text {
            if character == "(" { depth += 1 }
            if character == ")" { depth -= 1 }
            if depth < 0 { return false }
        }
        return depth == 0
    }

    private static func removingParentheticalParts(from text: String) -> String {
        var depth = 0
        var result = ""
        for character in text {
            if character == "(" {
                depth += 1
            } else if character == ")" {
                depth -= 1
            } else if depth == 0 {
                result.append(character)
            }
        }
        return result
    }
}
