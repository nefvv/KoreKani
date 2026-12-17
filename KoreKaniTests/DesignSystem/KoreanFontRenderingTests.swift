import SwiftUI
import Testing
@testable import KoreKani

/// The chosen Korean font must survive a design's Latin style: `.fontDesign` at the root (even
/// `.default`) made SwiftUI draw every bundled font as the system font.
@MainActor
struct KoreanFontRenderingTests {
    private func png(_ font: KoreanFont, design: Font.Design) -> Data? {
        let view = KoreanText("학교", size: .title)
            .environment(\.koreanFont, font)
            .fontDesign(design)
            .padding()
            .background(Color.white)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return renderer.uiImage?.pngData()
    }

    @Test(arguments: [Font.Design.default, .rounded, .serif])
    func bundledFontsAreDrawnUnderEveryDesign(design: Font.Design) throws {
        let standard = try #require(png(.standard, design: design))
        for font in KoreanFont.allCases where font != .standard {
            let custom = try #require(png(font, design: design))
            #expect(custom != standard, "\(font) is drawn with the system font under \(design)")
        }
    }
}
