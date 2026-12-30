import XCTest

/// R22.1, R22.4: Settings → "Design & Schrift", pick Pop and a Korean font, go back to Home.
/// Screenshots are attached per step.
final class AppearanceUITests: XCTestCase {
    private var shotNumber = 0

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testChooseDesignAndFont() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()
        tap(app.buttons["Überspringen"])

        tap(app.tabBars.buttons["Einstellungen"])
        snap(app, "settings")
        tap(app.descendants(matching: .any)["settings-appearance"].firstMatch)

        let standard = app.buttons["theme-bluete"]
        waitFor(standard)
        XCTAssertTrue(standard.isSelected, "Kirschblüte is the default design")
        snap(app, "appearance-bluete")
        let pop = app.buttons["theme-pop"]
        scrollTo(pop, in: app)
        XCTAssertFalse(pop.isSelected)
        snap(app, "appearance-more")

        pop.tap()
        XCTAssertTrue(pop.isSelected, "the checkmark moved to Pop")
        XCTAssertFalse(standard.isSelected)
        snap(app, "appearance-pop")

        let font = app.buttons["font-jua"]
        scrollTo(font, in: app, maxSwipes: 8)
        XCTAssertFalse(font.isSelected)
        font.tap()
        // The tapped row stays in view: a Form used to jump to the top on a font change.
        XCTAssertTrue(font.isHittable, "the font list stays where it was")
        XCTAssertTrue(font.isSelected)
        XCTAssertFalse(app.buttons["font-standard"].isSelected)
        snap(app, "appearance-font")

        app.navigationBars.buttons.firstMatch.tap()
        let appearanceRow = app.descendants(matching: .any)["settings-appearance"].firstMatch
        waitFor(appearanceRow)
        XCTAssertTrue(appearanceRow.label.contains("Pop"), "the row shows the new design at once: \(appearanceRow.label)")
        tap(app.tabBars.buttons["Start"])
        waitFor(app.tabBars.buttons["Start"])
        snap(app, "home-pop-jua")

        // Seoul bei Nacht forces dark; switching back to Garten must make the window light again.
        tap(app.tabBars.buttons["Einstellungen"])
        tap(appearanceRow)
        scrollTo(app.buttons["theme-nacht"], in: app)
        tap(app.buttons["theme-nacht"])
        XCTAssertTrue(app.buttons["theme-nacht"].isSelected)
        snap(app, "appearance-nacht")
        tap(app.buttons["theme-garten"])
        XCTAssertTrue(app.buttons["theme-garten"].isSelected)
        app.navigationBars.buttons.firstMatch.tap()
        tap(app.tabBars.buttons["Start"])
        waitFor(app.tabBars.buttons["Start"])
        snap(app, "home-garten-after-nacht")
    }

    // MARK: - Helpers

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        shotNumber += 1
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = String(format: "%02d-", shotNumber) + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
