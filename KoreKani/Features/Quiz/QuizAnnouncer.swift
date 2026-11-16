import SwiftUI
import KoreanCore

/// VoiceOver announcements for the question flow (R11.5). One `QuestionView` stays on screen for
/// the whole quiz, so VoiceOver focus does not move when a new question, a retry message or the
/// feedback appears: these are spoken instead. Korean parts keep their `ko` tag.
@MainActor
enum QuizAnnouncer {
    /// "Bedeutung? 물" / "Auf Koreanisch? Wasser".
    static func question(_ question: Question) {
        var text = AttributedString(localized: question.facet.label)
        text += AttributedString(" ")
        text += question.facet == .meaning ? .korean(question.prompt) : AttributedString(question.prompt)
        post(text)
    }

    static func retry(_ retry: QuizRetry, facet: Facet) {
        switch retry {
        case .wrongScript:
            let label = String(localized: facet.label)
            post(AttributedString(localized: "quiz.retry.wrongscript \(label)", table: "Quiz"))
        case .otherItem(let hint):
            post(AttributedString(localized: "quiz.retry.otheritem \(hint)", table: "Quiz"))
        }
    }

    static func feedback(_ outcome: AnswerOutcome, question: Question, locale: String) {
        switch outcome {
        case .correct:
            post(AttributedString(localized: "quiz.feedback.correct", table: "Quiz"))
        case .correctWithTypo(let matched):
            post(AttributedString(localized: "quiz.feedback.typo \(matched)", table: "Quiz"))
        case .wrong(let diff):
            var text = AttributedString(localized: "quiz.feedback.wrong", table: "Quiz")
            text += AttributedString(". ")
            text += AttributedString(localized: "quiz.feedback.answer", table: "Quiz")
            text += AttributedString(": ")
            text += .korean(question.item.korean)
            text += AttributedString(", ")
            text += AttributedString(question.item.meaning(for: locale).primary)
            if let syllables = FeedbackView.differingSyllables(in: question.item.korean, diff: diff) {
                text += AttributedString(". ")
                text += AttributedString(localized: "quiz.feedback.diff", table: "Quiz")
                text += AttributedString(" ")
                text += .korean(syllables)
            }
            post(text)
        case .wrongScript, .otherItem:
            break
        }
    }

    private static func post(_ text: AttributedString) {
        AccessibilityNotification.Announcement(text).post()
    }
}
