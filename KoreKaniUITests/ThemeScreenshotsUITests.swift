import XCTest

/// R22: one set of screenshots per design (Home, Wörter, Settings → Design & Schrift, first review
/// question) with the DEBUG profile "steady" (reviews are due). `-settings.theme <id>` sets the
/// design through UserDefaults. One test per design, so one failure hides nothing.
final class ThemeScreenshotsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testBluete() { run("bluete") }
    @MainActor func testSeoul() { run("seoul") }
    @MainActor func testJeju() { run("jeju") }
    @MainActor func testBusan() { run("busan") }
    @MainActor func testHerbst() { run("herbst") }
    @MainActor func testWinter() { run("winter") }
    @MainActor func testBoseong() { run("boseong") }
    @MainActor func testGyeongju() { run("gyeongju") }
    @MainActor func testGarten() { run("garten") }
    @MainActor func testHanji() { run("hanji") }
    @MainActor func testNacht() { run("nacht") }
    @MainActor func testPop() { run("pop") }
    @MainActor func testTaegeuk() { run("taegeuk") }

    @MainActor private func run(_ theme: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-profile", "steady", "-settings.theme", theme, "-settings.autoPlayAudio", "NO"]
        app.launch()
        waitFor(app.tabBars.buttons["Start"], timeout: 60)
        snap(app, "theme-\(theme)-1-home")

        app.tabBars.buttons["Wörter"].tap()
        waitFor(app.navigationBars.firstMatch)
        snap(app, "theme-\(theme)-2-words")

        app.tabBars.buttons["Einstellungen"].tap()
        let row = app.descendants(matching: .any)["settings-appearance"].firstMatch
        waitFor(row)
        row.tap()
        waitFor(app.buttons["theme-\(theme)"])
        scrollTo(app.buttons["theme-\(theme)"], in: app)
        XCTAssertTrue(app.buttons["theme-\(theme)"].isSelected)
        snap(app, "theme-\(theme)-3-appearance")

        app.tabBars.buttons["Start"].tap()
        for _ in 0..<4 { app.swipeDown() }
        let review = app.buttons["Wiederholen"]
        waitFor(review)
        XCTAssertTrue(review.isHittable, "the due-reviews button is on screen")
        review.tap()
        waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
        snap(app, "theme-\(theme)-4-review")
    }

    // MARK: - Helpers

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
