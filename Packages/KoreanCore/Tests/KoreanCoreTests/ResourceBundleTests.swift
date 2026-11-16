import Foundation
import Testing
@testable import KoreanCore

/// T0.3: the content is found through the package's resource bundle.
@Suite struct ResourceBundleTests {
    @Test func manifestIsInTheBundle() {
        let url = ContentLoader.bundledBaseURL.appendingPathComponent("manifest.json")
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test func levelOneIsInTheBundle() {
        let url = ContentLoader.bundledBaseURL.appendingPathComponent("levels/level-01.json")
        #expect(FileManager.default.fileExists(atPath: url.path))
    }
}
