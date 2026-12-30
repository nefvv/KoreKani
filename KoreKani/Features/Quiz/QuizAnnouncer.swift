import SwiftUI
import KoreanCore

/// VoiceOver announcements for the question flow (R11.5). One `QuestionView` stays on screen for
/// the whole quiz, so VoiceOver focus does not move when a new question, a retry message or the
/// feedback appears: these are spoken instead. Korean parts keep their `ko` tag.
@MainActor
enum QuizAnnouncer {
    /// "Bedeutung? 물" / "Auf Koreanisch? Wasser".
    /// `prefix`: the speed-mode notice, spoken together with the next question so the two
    /// announcements do not cut each other off.
    /// `hidesWord`: a listening question is announced without its word, which is spoken anyway.
    static func question(_ question: Question, hidesWord: Bool = false, prefix: AttributedString? = nil) {
        var text = prefix.map { $0 + AttributedString(". ") } ?? AttributedString()
        text += AttributedString(localized: question.facet.label)
        text += AttributedString(" ")
        if hidesWord {
            text += AttributedString(localized: "quiz.listening.title", table: "Quiz")
        } else {
            text += question.facet == .meaning ? .korean(question.prompt) : AttributedString(question.prompt)
        }
        if let cloze = question.cloze {
            text += AttributedString(". ") + ClozePrompt.spokenSentence(cloze, isFilled: false)
            text += AttributedString(" " + cloze.translation)
        }
        post(text)
    }

    /// "Richtig. Aufgestiegen auf Keimling II." / "Richtig."
    static func speedNoticeText(_ notice: QuizSpeedNotice) -> AttributedString {
        var text = AttributedString(localized: "quiz.speed.correct", table: "Quiz")
        if case .moved(let change) = notice { text += AttributedString(". ") + stageChangeText(change) }
        return text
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

    static func feedback(_ outcome: AnswerOutcome, question: Question, locale: String, stageChange: StageChange? = nil) {
        switch outcome {
        case .correct:
            var text = AttributedString(localized: "quiz.feedback.correct", table: "Quiz")
            if let stageChange { text += AttributedString(" ") + stageChangeText(stageChange) }
            post(text)
        case .correctWithTypo(let matched):
            var text = AttributedString(localized: "quiz.feedback.typo \(matched)", table: "Quiz")
            if let stageChange { text += AttributedString(" ") + stageChangeText(stageChange) }
            post(text)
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

    /// "Aufgestiegen auf Keimling II." / "Jetzt auf Keimling I." / "Bleibt auf Keimling I."
    static func stageChangeText(_ change: StageChange) -> AttributedString {
        let name = String(localized: change.stage.displayName)
        switch change.direction {
        case .up: return AttributedString(localized: "quiz.stagechange.up \(name)", table: "Quiz")
        case .down: return AttributedString(localized: "quiz.stagechange.down \(name)", table: "Quiz")
        case .same: return AttributedString(localized: "quiz.stagechange.same \(name)", table: "Quiz")
        }
    }

    private static func post(_ text: AttributedString) {
        AccessibilityNotification.Announcement(text).post()
    }
}
