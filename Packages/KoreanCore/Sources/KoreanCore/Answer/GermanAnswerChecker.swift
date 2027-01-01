import Foundation

public enum GermanCheckResult: Sendable, Equatable {
    case correct
    /// Accepted only through typo tolerance (R6.2). `matched` is the accepted answer the input
    /// was matched against, in its readable (not normalized) form, e.g. "Milch".
    case correctWithTypo(matched: String)
    case wrong
    /// The input is Hangul (R6.5).
    case wrongScript
}

/// Checks a typed German answer for a Meaning question (design §7.1, R6.1–R6.3, R6.5).
public enum GermanAnswerChecker {
    /// Allowed edit distance by the length of the (normalized) accepted answer:
    /// ≤ 3 → 0, 4–6 → 1, ≥ 7 → 2.
    public static func tolerance(forLength length: Int) -> Int {
        switch length {
        case ..<4: 0
        case 4...6: 1
        default: 2
        }
    }

    /// Matching, in this order:
    ///
    /// 1. the normalized input is in the item's normalized `rejected` set → `.wrong`
    /// 2. the input contains Hangul → `.wrongScript`
    /// 3. exact match with a key of accepted ∪ primary ∪ user synonyms → `.correct`; digits in the
    ///    input also count as the written number (R6.8: "6" for "sechs")
    /// 4. Levenshtein distance ≤ tolerance against any of those keys → `.correctWithTypo`, unless the
    ///    input names another number ("drei Tage" is no typo of "zwei Tage")
    /// 5. otherwise `.wrong`
    ///
    /// Accepted answers, the primary and the user synonyms are expanded before normalization
    /// (`GermanNormalizer.keys(forAnswer:)`). An empty input is `.wrong`.
    public static func check(_ input: String, item: ContentItem, locale: String, userSynonyms: [String] = []) -> GermanCheckResult {
        let normalizedInput = GermanNormalizer.normalize(input)
        guard !normalizedInput.isEmpty else { return .wrong }

        let meaning = item.meaning(for: locale)
        let rejected = Set((meaning.rejected ?? []).map(GermanNormalizer.normalize))
        if rejected.contains(normalizedInput) { return .wrong }
        if Hangul.containsHangul(input) { return .wrongScript }

        let candidates = ([meaning.primary] + meaning.accepted + userSynonyms).flatMap { answer in
            GermanNormalizer.expand(answer).map { (readable: $0, key: GermanNormalizer.normalize($0)) }
        }.filter { !$0.key.isEmpty }

        let readings = Set([normalizedInput] + GermanNumbers.spelledOut(input).map(GermanNormalizer.normalize))
        if candidates.contains(where: { readings.contains($0.key) }) { return .correct }

        let numbers = GermanNumbers.numberWords(in: normalizedInput)
        var best: (readable: String, distance: Int)?
        for candidate in candidates {
            let distance = Levenshtein.distance(normalizedInput, candidate.key)
            guard distance <= tolerance(forLength: candidate.key.count),
                  numbers.isSubset(of: GermanNumbers.numberWords(in: candidate.key))
            else { continue }
            if distance < (best?.distance ?? Int.max) {
                best = (candidate.readable, distance)
            }
        }
        return best.map { .correctWithTypo(matched: $0.readable) } ?? .wrong
    }
}
