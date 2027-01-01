import KoreanCore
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

    /// A syllable that a font lacks would be drawn in another font, in the middle of a word.
    @Test func everyFontHasEverySyllableOfTheContent() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        let texts = try content.allItems.flatMap { [$0.korean] + ($0.examples ?? []).map(\.ko) }
            + Story.loadAll().flatMap(\.lines).flatMap(\.ko).map(\.text)
        let syllables = Set(texts.joined()).filter(Hangul.isHangulSyllable)
        #expect(syllables.count > 900)
        for font in KoreanFont.allCases {
            for weight in [Font.Weight.regular, .bold] {
                guard let name = font.postScriptName(for: weight) else { continue }
                #expect(FontRegistry.isAvailable(name))
                let face = CTFontCreateWithName(name as CFString, 20, nil)
                let missing = syllables.filter { syllable in
                    var units = Array(String(syllable).utf16)
                    var glyphs = [CGGlyph](repeating: 0, count: units.count)
                    return !CTFontGetGlyphsForCharacters(face, &units, &glyphs, units.count)
                }
                #expect(missing.isEmpty, "\(name) lacks \(missing.sorted())")
            }
        }
    }
}
