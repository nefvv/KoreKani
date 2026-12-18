import XCTest

/// R21: turn the Lern-Sperre on with a password in Settings, see the card on Home, and use
/// "Notfall-Entsperren" (a wrong password first). Launches with `-uitest-reset`, which keeps the
/// password out of the Keychain. Screenshots are attached per step.
final class LearningLockUITests: XCTestCase {
    private var shotNumber = 0

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testTurnOnSeeTheCardAndUnlockInAnEmergency() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()
        tap(app.buttons["Überspringen"])

        // Settings: the section, the switch, the password prompt.
        tap(app.tabBars.buttons["Einstellungen"])
        let toggle = app.switches["lock-toggle"]
        scrollTo(toggle, in: app)
        snap(app, "settings-lock-off")
        // The switch sits at the right edge of its row; a tap in the middle hits the label.
        waitFor(toggle)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let first = app.secureTextFields["lock-field-1"]
        type("1234", into: first)
        let second = app.secureTextFields["lock-field-2"]
        type("1235", into: second)
        snap(app, "setup-mismatch-before")
        tap(app.buttons["lock-submit"])
        waitFor(app.staticTexts["Die beiden Passwörter sind nicht gleich."])
        snap(app, "setup-mismatch")
        type("\u{8}4", into: second)
        tap(app.buttons["lock-submit"])

        // Right after setup the Kurzbefehle guide opens.
        waitFor(app.buttons["lock-guide-done"])
        snap(app, "setup-guide")
        tap(app.buttons["lock-guide-done"])

        // The switch is on and shows the details.
        waitFor(app.staticTexts["Notfall-Entsperrungen diese Woche"])
        scrollTo(app.staticTexts["Notfall-Entsperrungen diese Woche"], in: app)
        snap(app, "settings-lock-on")

        // Home: the card (nothing is due, so the goal is one lesson).
        tap(app.tabBars.buttons["Start"])
        waitFor(app.staticTexts["Lern-Sperre aktiv – eine Lektion bis zum Tagesziel"])
        snap(app, "home-lock-card")

        // Emergency unlock: wrong password, then the right one. The button text is R21.4's.
        waitFor(app.buttons["lock-emergency"])
        XCTAssertEqual(app.buttons["lock-emergency"].label, "Notfall-Entsperren")
        tap(app.buttons["lock-emergency"])
        let field = app.secureTextFields["lock-field-1"]
        waitFor(field)
        type("9999", into: field)
        tap(app.buttons["lock-submit"])
        waitFor(app.staticTexts["Falsches Passwort."])
        snap(app, "emergency-wrong")
        type("\u{8}\u{8}\u{8}\u{8}1234", into: field)
        tap(app.buttons["lock-submit"])

        let running = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Notfall-Entsperrung läuft bis'")).firstMatch
        waitFor(running)
        XCTAssertFalse(app.buttons["lock-emergency"].exists)
        snap(app, "home-lock-emergency")
    }

    // MARK: - Helpers

    /// Types into a field once it really has keyboard focus: right after a sheet appears, a tap can
    /// land before the field accepts focus ("Neither element nor any descendant has keyboard focus").
    @MainActor private func type(_ text: String, into field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        waitFor(field, file: file, line: line)
        for _ in 0..<3 {
            if (field.value(forKey: "hasKeyboardFocus") as? Bool) == true { break }
            field.tap()
            _ = XCTWaiter.wait(for: [XCTestExpectation(description: "focus")], timeout: 0.5)
        }
        field.typeText(text)
    }

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        shotNumber += 1
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = String(format: "%02d-", shotNumber) + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        waitFor(element, file: file, line: line)
        element.tap()
    }

    @MainActor private func waitFor(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing: \(element)", file: file, line: line)
    }

    @MainActor private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < 8 {
            app.swipeUp()
            swipes += 1
        }
    }
}
