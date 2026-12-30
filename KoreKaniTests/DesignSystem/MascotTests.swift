import SwiftUI
import Testing
@testable import KoreKani

/// R30.1: Kani stays on the progress bar, whatever the fraction.
@MainActor
struct MascotTests {
    @Test func kaniNeverLeavesTheBar() {
        let width: CGFloat = 358, size = ThemeProgressBar.mascotSize
        #expect(ThemeProgressBar.mascotX(filled: 8, width: width) == 0)
        #expect(ThemeProgressBar.mascotX(filled: width, width: width) == width - size)
        #expect(ThemeProgressBar.mascotX(filled: 179, width: width) == 179 - size / 2)
        // Before the first layout the bar has no width.
        #expect(ThemeProgressBar.mascotX(filled: 8, width: 0) == 0)
    }

    /// Every mood is drawn, and each one differently (never colour alone, R30.1).
    @Test func everyMoodLooksDifferent() throws {
        let pictures = try MascotMood.allCases.map { mood in
            try #require(ImageRenderer(content: MascotView(mood: mood, size: 40)).uiImage?.pngData())
        }
        #expect(Set(pictures).count == MascotMood.allCases.count)
    }
}
