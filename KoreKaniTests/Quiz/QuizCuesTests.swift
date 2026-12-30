import KoreanCore
import Testing
@testable import KoreKani

@Suite struct QuizCuesTests {
    @Test func oneCuePerJudgedAnswer() {
        #expect(QuizCues.cue(for: .correct) == .correct)
        #expect(QuizCues.cue(for: .correctWithTypo(matched: "Wasser")) == .correct)
        #expect(QuizCues.cue(for: .wrong(diff: nil)) == .wrong)
        #expect(QuizCues.cue(for: .wrongScript) == nil)
    }

    @Test func speechWaitsOnlyForAChimeThatSounds() {
        #expect(QuizCues.delay(followsCue: true, sounds: true) == QuizCues.chime)
        #expect(QuizCues.delay(followsCue: true, sounds: false) == nil)
        #expect(QuizCues.delay(followsCue: false, sounds: true) == nil)
    }

    @MainActor @Test func mascotFollowsTheOutcome() {
        #expect(MascotMood(outcome: nil) == .idle)
        #expect(MascotMood(outcome: .correct) == .happy)
        #expect(MascotMood(outcome: .wrong(diff: nil)) == .oops)
    }

    @MainActor @Test func openGapDoesNotSayTheWord() {
        let cloze = ClozeSentence(before: "저는 ", gap: "학교", after: "에 가요.", translation: "Ich gehe zur Schule.", isDictionaryForm: true)
        let open = String(ClozePrompt.spokenSentence(cloze, isFilled: false).characters)
        #expect(!open.contains("학교"))
        #expect(String(ClozePrompt.spokenSentence(cloze, isFilled: true).characters) == cloze.sentence)
    }
}
