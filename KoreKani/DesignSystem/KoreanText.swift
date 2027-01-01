import SwiftUI

extension AttributedString {
    /// `text` tagged as Korean so VoiceOver pronounces it with a Korean voice (R11.5).
    static func korean(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        result.languageIdentifier = "ko"
        return result
    }
}

/// Korean text with the `ko` language tag. Every Korean string on screen uses this (or
/// `AttributedString.korean`), never a plain `Text(String)`.
struct KoreanText: View {
    /// Sizes are fixed point sizes scaled with Dynamic Type (`@ScaledMetric`, design §8).
    enum Size {
        /// The main word, 64 pt semibold (lesson card, question prompt).
        case hero
        /// 40 pt: feedback, level headers.
        case title
        /// 28 pt: options, tiles, answer rows.
        case headline
        /// 20 pt: a text to read (stories).
        case reading
        /// Body size: list rows, examples.
        case body
    }

    private let text: String
    private let size: Size
    private let weight: Font.Weight
    private let emphasized: Range<String.Index>?
    @Environment(\.koreanFont) private var koreanFont
    @Environment(\.theme) private var theme

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize = 64
    @ScaledMetric(relativeTo: .title) private var titleSize = 40
    @ScaledMetric(relativeTo: .title2) private var headlineSize = 28
    @ScaledMetric(relativeTo: .title3) private var readingSize = 20
    @ScaledMetric(relativeTo: .body) private var bodySize = 17

    /// `emphasized`: a part of `text` in bold and the tint colour (some Korean fonts have one weight only).
    init(_ text: String, size: Size = .hero, weight: Font.Weight? = nil, emphasized: Range<String.Index>? = nil) {
        self.emphasized = emphasized
        self.text = text
        self.size = size
        self.weight = weight ?? (size == .body || size == .reading ? .regular : .semibold)
    }

    private var points: CGFloat {
        switch size {
        case .hero: heroSize
        case .title: titleSize
        case .headline: headlineSize
        case .reading: readingSize
        case .body: bodySize
        }
    }

    /// Hero and title shrink (down to half) instead of breaking a word across lines; a phrase
    /// with spaces may take a second line. Body, reading and headline wrap normally and inherit the
    /// caller's alignment.
    private var isDisplay: Bool { size == .hero || size == .title }

    private var content: AttributedString {
        var result = AttributedString.korean(text)
        if let emphasized, let range = Range(emphasized, in: result) {
            result[range].font = koreanFont.font(size: points, weight: .bold)
            result[range].foregroundColor = theme.tint
        }
        return result
    }

    var body: some View {
        Text(content)
            .hangulFont(koreanFont.font(size: points, weight: weight))
            .lineLimit(isDisplay ? (text.contains(" ") ? 2 : 1) : nil)
            .minimumScaleFactor(isDisplay ? 0.5 : 1)
            .multilineTextAlignment(isDisplay ? .center : .leading)
    }
}
