import SwiftUI
import Testing
import KoreanCore
@testable import KoreKani

@Suite("PronouncerTests")
@MainActor
struct PronouncerTests {
    private var item: ContentItem { Fixture.content(itemsPerLevel: [3]).allItems[0] }

    @Test func autoPlaySpeaksTheKoreanWordWhenEnabled() {
        let pronouncer = RecordingPronouncer(isAvailable: true)
        let spoke = PronunciationAutoPlay.speak(item, enabled: true, with: pronouncer)
        #expect(spoke)
        #expect(pronouncer.spoken == [item.korean])
        #expect(!pronouncer.spoken.contains(item.meaning(for: "de").primary))
    }

    @Test func autoPlaySilentWhenSettingOff() {
        let pronouncer = RecordingPronouncer(isAvailable: true)
        #expect(!PronunciationAutoPlay.speak(item, enabled: false, with: pronouncer))
        #expect(pronouncer.spoken.isEmpty)
    }

    @Test func autoPlaySilentWithoutVoice() {
        let pronouncer = RecordingPronouncer(isAvailable: false)
        #expect(!PronunciationAutoPlay.speak(item, enabled: true, with: pronouncer))
        #expect(pronouncer.spoken.isEmpty)
    }

    @Test func recordingPronouncerRecordsInOrderAndStops() {
        let pronouncer = RecordingPronouncer()
        pronouncer.speak("물")
        pronouncer.speak("불")
        pronouncer.stop()
        #expect(pronouncer.spoken == ["물", "불"])
        #expect(pronouncer.stopCount == 1)
        pronouncer.isAvailable = false
        #expect(!pronouncer.isAvailable)
    }

    /// The default must not assume the main actor: SwiftUI may build it on any thread.
    @Test func environmentDefaultIsOneInstanceBuiltOffTheMainActor() async {
        let offMain = await Task.detached { EnvironmentValues().pronouncer }.value
        let onMain = EnvironmentValues().pronouncer
        #expect(offMain === onMain)
        #expect(!(onMain is RecordingPronouncer))
    }

    @Test func autoPlaySettingDefaultsOff() {
        let model = AppModel.preview(content: Fixture.content(itemsPerLevel: [1]), clock: FixedClock(Fixture.date), defaults: Fixture.defaults())
        #expect(!model.settings.autoPlayAudio)
    }
}
