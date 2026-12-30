import Foundation

/// An example sentence with a gap where its word stands (R28), e.g. "저는 ___에 가요." for 학교.
public struct ClozeSentence: Sendable, Equatable {
    /// The sentence up to the gap.
    public let before: String
    /// What fills the gap, as it stands in the sentence: 학교, but also an inflected 놀랐어요.
    public let gap: String
    /// The rest of the sentence, starting right behind the gap (에 가요.).
    public let after: String
    public let translation: String
    /// The gap is the word as it is learned, so typing or building the word fills it.
    public let isDictionaryForm: Bool

    public init(before: String, gap: String, after: String, translation: String, isDictionaryForm: Bool) {
        self.before = before
        self.gap = gap
        self.after = after
        self.translation = translation
        self.isDictionaryForm = isDictionaryForm
    }

    /// The complete sentence.
    public var sentence: String { before + gap + after }

    /// The first example of `item` that works with a gap: the word is found with confidence, there is
    /// something left to read around it, and the rest does not give the word away.
    public static func make(from item: ContentItem, locale: String) -> ClozeSentence? {
        for example in item.examples ?? [] {
            guard let range = ExampleHighlighter.range(of: item.korean, in: example.ko) else { continue }
            let before = String(example.ko[..<range.lowerBound])
            let gap = String(example.ko[range])
            let after = String(example.ko[range.upperBound...])
            guard Hangul.syllables(before + after).filter(Hangul.isHangulSyllable).count >= 2,
                  !before.contains(gap), !after.contains(gap),
                  let translation = example.translation[locale] ?? example.translation.sorted(by: { $0.key < $1.key }).first?.value
            else { continue }
            return ClozeSentence(before: before, gap: gap, after: after, translation: translation, isDictionaryForm: gap == item.korean)
        }
        return nil
    }
}
