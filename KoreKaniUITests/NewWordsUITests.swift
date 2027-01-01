import XCTest

/// Words the learner already knows (R4.9) in a lesson, and the page that explains the stages (R33).
final class NewWordsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testKnownWordsInALesson() {
        // A fresh install, so Home counts only what this test does.
        let app = launch([])
        for _ in 1...2 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Los geht's"])
        tap(app.buttons["Neue Wörter lernen"].firstMatch)
        let good = app.buttons["lesson-known-good"].firstMatch
        waitFor(good)
        snap(app, "lesson-1-card")

        // Marked by mistake: "Rückgängig" brings the card back.
        good.tap()
        let undo = app.buttons["lesson-undo"].firstMatch
        waitFor(undo)
        snap(app, "lesson-2-harvested")
        undo.tap()
        wait(for: undo, "exists == false")

        good.tap()
        waitFor(undo)
        app.buttons["lesson-known-some"].firstMatch.tap()
        waitFor(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Pflanze: erste Frage'")).firstMatch)
        snap(app, "lesson-3-plant")
        // Two new words have joined: the lesson still has five.
        for card in 1...5 {
            waitFor(app.staticTexts["Wort \(card) von 5"])
            tap(card < 5 ? app.buttons["Weiter"] : app.buttons["Quiz starten"])
        }
        waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
        app.buttons["Beenden"].firstMatch.tap()

        // Home counts one plant and one harvested word.
        waitFor(app.tabBars.buttons["Start"])
        for (group, name) in [("Pflanze", "home-plant"), ("Geerntet", "home-harvested")] {
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", group)).firstMatch
            let other = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", group)).firstMatch
            let found = row.waitForExistence(timeout: 3) ? row : other
            scrollTo(found, in: app)
            XCTAssertTrue(found.label.contains("1") || (found.value as? String)?.contains("1") == true, "\(group): \(found.label)")
            snap(app, name)
        }
    }

    @MainActor func testGuideExplainsTheStages() {
        let app = launch(["-profile", "waiting"])
        openSettings("settings-guide", in: app)
        waitFor(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Spaced Repetition System'")).firstMatch)
        snap(app, "guide-1")
        app.swipeUp()
        snap(app, "guide-2")
        let day = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Mach zuerst'")).firstMatch
        scrollTo(day, in: app)
        waitFor(day)
        snap(app, "guide-3")
    }

    @MainActor private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-settings.autoPlayAudio", "NO"] + arguments
        app.launch()
        return app
    }

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
