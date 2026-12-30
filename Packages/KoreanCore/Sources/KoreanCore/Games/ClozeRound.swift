import Foundation

/// One game of "Lückentext" (R31.8): sentences with a gap and four words to choose from, each in the form
/// it has in a sentence.
public struct ClozeRound: Sendable, Equatable {
    public struct Question: Sendable, Equatable {
        public let item: ContentItem
        public let sentence: ClozeSentence
        /// Four different texts, one of them `sentence.gap`.
        public let options: [String]
    }

    public static let sentenceCount = 8
    public static let minimumSentences = 4

    public let questions: [Question]
    public private(set) var index = 0
    /// The tapped option of the current question; nil until answered.
    public private(set) var chosen: String?
    public private(set) var correctCount = 0

    public var current: Question? { index < questions.count ? questions[index] : nil }
    public var isFinished: Bool { index >= questions.count }
    public var progress: Double { questions.isEmpty ? 0 : Double(index) / Double(questions.count) }
    public var blossoms: Int { SortRound.blossoms(correct: correctCount, total: questions.count) }

    /// Answers the current question. Returns whether it was right; a second answer is ignored (nil).
    @discardableResult
    public mutating func choose(_ option: String) -> Bool? {
        guard chosen == nil, let current else { return nil }
        chosen = option
        let isRight = option == current.sentence.gap
        if isRight { correctCount += 1 }
        return isRight
    }

    public mutating func advance() {
        guard chosen != nil else { return }
        chosen = nil
        index += 1
    }

    /// `unlocked`: words that may stand in as wrong options when the learned ones are not enough.
    /// nil with fewer than `minimumSentences` usable sentences.
    public static func make(deal: GameDeal, unlocked: [ContentItem]) -> ClozeRound? {
        var rng = deal.rng
        let learned = Set(deal.words.map(\.id))
        let pools = [deal.words.shuffled(using: &rng), unlocked.filter { !learned.contains($0.id) }.shuffled(using: &rng)]
        var sentences: [String: ClozeSentence?] = [:]
        func sentence(of item: ContentItem) -> ClozeSentence? {
            if let known = sentences[item.id] { return known }
            let made = ClozeSentence.make(from: item, locale: deal.locale)
            sentences[item.id] = .some(made)
            return made
        }

        /// The gap of the answer plus three others, from the closest kind of word to any learned one.
        func options(for item: ContentItem, gap: ClozeSentence) -> [String]? {
            let meanings = GermanNormalizer.meaningKeys(item, locale: deal.locale)
            var texts = [gap.gap]
            // (same word class, inflected like the gap)
            for (sameClass, sameForm) in [(true, true), (false, true), (false, false)] {
                for pool in pools {
                    for other in pool where texts.count < 4 {
                        guard other.id != item.id, other.korean != item.korean,
                              !sameClass || other.wordClass == item.wordClass
                        else { continue }
                        let text: String
                        if sameForm, !gap.isDictionaryForm {
                            guard let made = sentence(of: other), !made.isDictionaryForm else { continue }
                            text = made.gap
                        } else {
                            text = other.korean
                        }
                        guard !texts.contains(text),
                              meanings.isDisjoint(with: GermanNormalizer.meaningKeys(other, locale: deal.locale))
                        else { continue }
                        texts.append(text)
                    }
                }
            }
            return texts.count == 4 ? texts : nil
        }

        var questions: [Question] = []
        var used: Set<String> = []
        for item in deal.words where questions.count < sentenceCount {
            guard let made = sentence(of: item), !used.contains(made.sentence),
                  let texts = options(for: item, gap: made)
            else { continue }
            used.insert(made.sentence)
            questions.append(Question(item: item, sentence: made, options: texts.shuffled(using: &rng)))
        }
        guard questions.count >= minimumSentences else { return nil }
        return ClozeRound(questions: questions)
    }
}
