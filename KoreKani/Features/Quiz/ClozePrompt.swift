import SwiftUI
import KoreanCore

/// The example sentence of a gap question (R28): the Korean sentence with a gap, its German
/// translation, and after the answer the word in the gap and a speaker button.
///
/// The open and the filled sentence lie on top of each other, so filling the gap moves nothing.
/// The gap has one fixed width: it must not tell how long the word is.
struct ClozePrompt: View {
    let cloze: ClozeSentence
    let isFilled: Bool

    @Environment(\.theme) private var theme
    @Environment(\.koreanFont) private var koreanFont
    @Environment(\.pronouncer) private var pronouncer
    @ScaledMetric(relativeTo: .title2) private var size = 24

    /// No-break spaces, so the gap never splits across two lines.
    static let gap = String(repeating: "\u{00A0}", count: 8)

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // `hidden()`, not opacity 0: the invisible sentence must not reach VoiceOver, it has the answer.
                sentence(filled: !isFilled).hidden()
                sentence(filled: isFilled)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(Self.spokenSentence(cloze, isFilled: isFilled)))
            .accessibilityIdentifier("cloze-sentence")
            HStack(spacing: 8) {
                Text(cloze.translation)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if pronouncer.isAvailable {
                    // Its space is kept while the gap is open; speaking would give the word away.
                    SpeakButton(text: cloze.sentence)
                        .opacity(isFilled ? 1 : 0)
                        .disabled(!isFilled)
                        .accessibilityHidden(!isFilled)
                }
            }
        }
    }

    private func sentence(filled: Bool) -> some View {
        var word = AttributedString.korean(filled ? cloze.gap : Self.gap)
        if filled {
            word.font = koreanFont.font(size: size, weight: .bold)
            word.foregroundColor = theme.tint
        } else {
            word.backgroundColor = theme.tint.opacity(0.2)
            word.underlineStyle = .single
        }
        return Text(AttributedString.korean(cloze.before) + word + AttributedString.korean(cloze.after))
            .hangulFont(koreanFont.font(size: size, weight: .medium))
            .foregroundStyle(theme.text)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// For VoiceOver: the open gap is read as "Lücke".
    static func spokenSentence(_ cloze: ClozeSentence, isFilled: Bool) -> AttributedString {
        if isFilled { return .korean(cloze.sentence) }
        let gap = AttributedString(" " + String(localized: "quiz.cloze.gap", table: "Quiz") + " ")
        return .korean(cloze.before) + gap + .korean(cloze.after)
    }
}

#if DEBUG
#Preview("Lückensatz") {
    let cloze = ClozeSentence(before: "저는 ", gap: "학교", after: "에 가요.", translation: "Ich gehe zur Schule.", isDictionaryForm: true)
    return VStack(spacing: 32) {
        ClozePrompt(cloze: cloze, isFilled: false)
        ClozePrompt(cloze: cloze, isFilled: true)
    }
    .padding()
    .environment(\.pronouncer, RecordingPronouncer())
}

#Preview("Frage mit Lückensatz") {
    QuestionView(question: Question.previewCloze, outcome: nil, canCorrect: false, submit: { _ in nil }, onContinue: {}, onCorrect: {})
        .environment(AppModel.firstLaunch)
}
#endif
