import KoreanCore
import Testing
@testable import KoreKani

/// R19: which installed voice speaks the next word.
struct VoicePickerTests {
    private let female = VoiceOption(id: "f", gender: .female, quality: .standard)
    private let male = VoiceOption(id: "m", gender: .male, quality: .standard)

    private func pick(_ voices: [VoiceOption], _ preference: VoicePreference, seed: UInt64 = 1) -> String? {
        var generator = SeededGenerator(seed: seed)
        return VoicePicker(voices: voices).voiceID(for: preference, using: &generator)
    }

    @Test func onlyFemaleAlwaysUsesFemale() {
        for preference in VoicePreference.allCases {
            #expect(pick([female], preference) == "f")
        }
        #expect(!VoicePicker(voices: [female]).hasMaleVoice)
    }

    @Test func bothVoicesFollowTheChoice() {
        #expect(pick([female, male], .female) == "f")
        #expect(pick([female, male], .male) == "m")
        #expect(VoicePicker(voices: [female, male]).hasMaleVoice)
    }

    @Test func maleWithoutMaleVoiceFallsBackToFemale() {
        #expect(pick([female], .male) == "f")
    }

    @Test func noVoiceGivesNil() {
        #expect(pick([], .alternating) == nil)
        #expect(VoicePicker(voices: []).isEmpty)
    }

    @Test func prefersTheBestQualityPerGender() {
        let voices = [
            VoiceOption(id: "f-default", gender: .female, quality: .standard),
            VoiceOption(id: "f-premium", gender: .female, quality: .premium),
            VoiceOption(id: "f-enhanced", gender: .female, quality: .enhanced),
            VoiceOption(id: "m-enhanced", gender: .male, quality: .enhanced),
            VoiceOption(id: "m-default", gender: .male, quality: .standard)
        ]
        #expect(pick(voices, .female) == "f-premium")
        #expect(pick(voices, .male) == "m-enhanced")
    }

    @Test func untaggedVoiceCountsAsFemaleOnlyWithoutATaggedOne() {
        let untagged = VoiceOption(id: "u", gender: .unspecified, quality: .premium)
        #expect(pick([untagged], .female) == "u")
        #expect(pick([untagged, male], .female) == "u")
        #expect(pick([untagged, female], .female) == "f")
    }

    @Test func onlyMaleVoiceIsUsedForEverything() {
        #expect(pick([male], .female) == "m")
    }

    @Test func alternatingGivesBothVoicesAndIsReproducible() {
        var generator = SeededGenerator(seed: 7)
        let picker = VoicePicker(voices: [female, male])
        let picks = (0..<40).map { _ in picker.voiceID(for: .alternating, using: &generator) }
        #expect(Set(picks) == ["f", "m"])
        var again = SeededGenerator(seed: 7)
        #expect(picks == (0..<40).map { _ in picker.voiceID(for: .alternating, using: &again) })
    }
}
