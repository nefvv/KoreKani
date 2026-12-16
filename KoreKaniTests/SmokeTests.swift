import Testing
import KoreanCore
@testable import KoreKani

/// The app target links KoreanCore and finds the bundled content.
struct SmokeTests {
    @Test func bundledContentLoads() throws {
        let content = try ContentLoader.loadBundled(preferredLanguages: ["de"])
        #expect(content.levels.first?.items.count == 30)
    }
}
