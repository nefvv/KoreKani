import XCTest

/// Launches every DEBUG test profile (`-profile <id>`, see docs/TEST_PROFILES.md) and attaches
/// screenshots: `profile-<id>-0-sheet` (level-up / completion sheet, only if one shows), `-1-home`,
/// `-2-home-scrolled`, `-3-words`, `-4-review` (first question, only if reviews are due).
/// `new` snaps the onboarding pages instead. One test per profile, so one failure hides nothing.
final class TestProfileUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testNew() { run("new") }
    @MainActor func testFirstWeek() { run("firstWeek") }
    @MainActor func testLevelUp() { run("levelUp") }
    @MainActor func testWaiting() { run("waiting") }
    @MainActor func testSteady() { run("steady") }
    @MainActor func testOverloaded() { run("overloaded") }
    @MainActor func testComeback() { run("comeback") }
    @MainActor func testLevel50() { run("level50") }
    @MainActor func testSkipped() { run("skipped") }
    @MainActor func testFinished() { run("finished") }

    // MARK: - Flow

    @MainActor private func run(_ id: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-profile", id]
        app.launch()
        let banner = app.descendants(matching: .any)["testProfileBanner"]
        waitFor(banner, timeout: 60)
        if id == "new" {
            onboardingPages(app)
            return
        }
        waitFor(app.tabBars.buttons["Start"], timeout: 30)
        dismissSheetIfShown(app, id: id)
        snap(app, "profile-\(id)-1-home")
        if id == "comeback" {
            // R2.7 / R2.8: the pile hint replaces the R2.6 hint; the forecast names the due count.
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Du hast ' AND label CONTAINS 'offene Wiederholungen'")).firstMatch.exists)
            XCTAssertFalse(app.staticTexts["Du hast gerade viele neue Wörter – Wiederholen festigt sie."].exists)
        }
        app.swipeUp()
        snap(app, "profile-\(id)-2-home-scrolled")
        app.tabBars.buttons["Wörter"].tap()
        if id == "level50" {
            // R7.8: the list opens at the current level, not at level 1.
            let header = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Level 50 '")).firstMatch
            XCTAssertTrue(header.waitForExistence(timeout: 5), "Wörter list did not open at level 50")
            XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Level 1 '")).firstMatch.exists)
        }
        snap(app, "profile-\(id)-3-words")
        if id == "level50" {
            // The position is kept when switching tabs.
            app.tabBars.buttons["Start"].tap()
            app.tabBars.buttons["Wörter"].tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Level 50 '")).firstMatch.waitForExistence(timeout: 5))
            snap(app, "profile-level50-3b-words-again")
        }
        app.tabBars.buttons["Start"].tap()
        scrollToTop(app)
        let review = app.buttons["Wiederholen"]
        if review.exists, review.isHittable {
            review.tap()
            waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
            snap(app, "profile-\(id)-4-review")
        }
    }

    @MainActor private func onboardingPages(_ app: XCUIApplication) {
        snap(app, "profile-new-1-onboarding-1")
        tap(app.buttons["Weiter"])
        snap(app, "profile-new-2-onboarding-2")
        tap(app.buttons["Weiter"])
        snap(app, "profile-new-3-onboarding-3")
    }

    /// A level-up or completion sheet waits on Home: snap it, then close it.
    @MainActor private func dismissSheetIfShown(_ app: XCUIApplication, id: String) {
        let levelUp = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH 'freigeschaltet!'")).firstMatch
        let completion = app.staticTexts["Du hast alle Level freigeschaltet"]
        if levelUp.waitForExistence(timeout: 3) {
            snap(app, "profile-\(id)-0-sheet")
            app.swipeDown()
        } else if completion.exists {
            snap(app, "profile-\(id)-0-sheet")
            app.buttons["Fertig"].tap()
        }
    }

    // MARK: - Helpers

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        waitFor(element, file: file, line: line)
        element.tap()
    }

    @MainActor private func waitFor(_ element: XCUIElement, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)", file: file, line: line)
    }

    @MainActor private func scrollToTop(_ app: XCUIApplication) {
        for _ in 0..<4 { app.swipeDown() }
    }
}
