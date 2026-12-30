import Foundation
import Testing
@testable import KoreKani

@Suite struct FeedbackTests {
    @Test func everyCueHasItsSoundInTheApp() {
        for cue in FeedbackCue.allCases {
            #expect(Bundle.main.url(forResource: cue.soundName, withExtension: "wav") != nil, "\(cue)")
        }
    }
}
