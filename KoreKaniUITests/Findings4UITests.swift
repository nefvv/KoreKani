import XCTest

/// Findings 4: feedback without speed mode, "Letzte 10", the level grid and the progress screen.
final class Findings4UITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// R5.5: with speed mode off a correct answer stays until "Weiter"; with it on it goes on at once.
    @MainActor func testCorrectAnswerWaitsWithoutSpeedMode() {
        // The lesson quiz: multiple choice only.
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-settings.autoPlayAudio", "NO"]
        app.launch()
        tap(app.buttons["Überspringen"])
        tap(app.buttons["Neue Wörter lernen"])
        for _ in 1...4 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Quiz starten"])
        waitFor(app.buttons["mc-option-correct"].firstMatch)
        let prompt = app.descendants(matching: .any)["question-prompt"].firstMatch
        let first = prompt.label
        tap(app.buttons["mc-option-correct"].firstMatch)
        waitFor(app.buttons["Weiter"])
        // Longer than the old automatic continue (at most 1.2 s).
        XCTAssertFalse(app.buttons["Weiter"].waitForNonExistence(timeout: 3), "went on by itself")
        XCTAssertEqual(prompt.label, first)
        snap(app, "f4-correct-waits")
        app.buttons["Weiter"].tap()
        wait(for: app.buttons["mc-option-correct"].firstMatch, "exists == true AND isEnabled == true")

        tap(app.buttons["Schnellmodus"].firstMatch)
        let second = prompt.label
        app.buttons["mc-option-correct"].firstMatch.tap()
        wait(for: prompt, "exists == false OR label != %@", second)
        XCTAssertFalse(app.buttons["Weiter"].exists)
    }

    /// R5.12: "Letzte 10" shows in a long session and disappears once used.
    @MainActor func testWrapUpButton() {
        let app = launch(profile: "overloaded")
        startReview(app)
        let wrapUp = app.buttons["wrap-up-button"].firstMatch
        waitFor(wrapUp)
        snap(app, "f4-wrapup-before")
        wrapUp.tap()
        wait(for: wrapUp, "exists == false")
        waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
        snap(app, "f4-wrapup-after")
    }

    /// R7.1, R23, R24: screenshots of the grid, a level, the progress card and the progress screen.
    @MainActor func testGridAndProgressScreens() {
        let app = launch(profile: "steady")
        let card = app.buttons["progress-card"].firstMatch
        waitFor(card)
        scrollTo(card, in: app)
        snap(app, "f4-home-card")
        card.tap()
        waitFor(app.descendants(matching: .any)["stats-screen"].firstMatch)
        snap(app, "f4-stats-top")
        app.swipeUp()
        snap(app, "f4-stats-bottom")

        app.tabBars.buttons["Wörter"].tap()
        waitFor(app.buttons["level-tile-12"].firstMatch)
        snap(app, "f4-grid")
        openLevel(12, in: app)
        snap(app, "f4-level-12")
    }

    @MainActor private func launch(profile: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-profile", profile, "-settings.autoPlayAudio", "NO"]
        app.launch()
        waitFor(app.tabBars.buttons["Start"], timeout: 90)
        return app
    }

    @MainActor private func startReview(_ app: XCUIApplication) {
        tap(app.buttons["Wiederholen"])
        waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
    }

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
