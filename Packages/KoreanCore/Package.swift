// swift-tools-version: 6.0
import PackageDescription

// KoreanCore holds all logic that does not need UI, plus the bundled content.
// It imports Foundation only, so `swift test` runs from the terminal and on Linux CI
// without the iOS Simulator (specs/README.md, Engineering rules).
let package = Package(
    name: "KoreanCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(name: "KoreanCore", targets: ["KoreanCore"]),
    ],
    targets: [
        .target(
            name: "KoreanCore",
            // The only copy of the content (specs/design.md §2).
            resources: [.copy("Resources/content")]
        ),
        .testTarget(
            name: "KoreanCoreTests",
            dependencies: ["KoreanCore"]
        ),
    ]
)
