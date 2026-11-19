import XCTest

/// Owner requests of findings 2 (R13–R15): the placement test from onboarding, practice after a
/// lesson, and skipping levels in "Vorwissen". Launches with `-uitest-reset` like `FlowUITests`;
/// screenshots are attached per step.
final class PlacementPracticeUITests: XCTestCase {
    private var shotNumber = 0

    override func setUp() {
        continueAfterFailure = false
    }

    /// Level 1: right, right, wrong, right, right → passed in multiple choice (never 3 in a row).
    /// Level 2: right → 3 in a row → typing; two wrong typed answers fail it. Result: level 2.
    @MainActor func testPlacementFromOnboarding() {
        let app = launchFresh()
        tap(app.buttons["Weiter"])
        tap(app.buttons["Weiter"])
        let placement = app.buttons["Ich kenne schon Wörter – Einstufungstest"]
        waitFor(placement)
        snap(app, "onboarding-3-placement")
        tap(placement)

        tap(app.buttons["Test starten"].firstMatch, before: "placement-intro")
        waitFor(app.staticTexts["Einstufungstest · Level 1"])
        for (number, right) in [true, true, false, true, true].enumerated() {
            answerChoice(app, right: right, name: "placement-l1-\(number + 1)")
        }
        waitFor(app.staticTexts["Einstufungstest · Level 2"])
        answerChoice(app, right: true, name: "placement-l2-1")

        for number in 2...3 {
            let field = app.textFields.firstMatch
            waitFor(field)
            snap(app, "placement-l2-\(number)-typing")
            field.typeText("ganz falsch\n")
            let next = app.buttons["Weiter"]
            waitFor(next)
            snap(app, "placement-l2-\(number)-wrong")
            next.tap()
        }

        waitFor(app.staticTexts["Du startest bei Level 2"])
        snap(app, "placement-result")
        tap(app.buttons["Übernehmen"])

        // Level 1 skipped without a sheet; level 2 opens with its level-up sheet (R13.5).
        waitFor(app.staticTexts["Level 2 freigeschaltet!"])
        snap(app, "placement-levelup")
    }

    @MainActor func testPracticeAfterLessonAndSkippingLevels() {
        let app = launchFresh()
        tap(app.buttons["Überspringen"])

        // One lesson of 5 words.
        tap(app.buttons["Neue Wörter lernen"])
        for _ in 1...4 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Quiz starten"])
        for number in 1...5 { answerChoice(app, right: true, name: "lesson-\(number)") }

        // No reviews due: the practice card (R15.1).
        let practice = app.buttons["Letzte Lektionen üben (5 Wörter)"]
        scrollTo(practice, in: app)
        waitFor(practice)
        snap(app, "home-practice-card")
        tap(practice)
        for number in 1...5 { answerChoice(app, right: true, name: "practice-\(number)") }
        waitFor(app.staticTexts["Beim Üben bleiben die Stufen unverändert."])
        snap(app, "practice-summary")
        tap(app.buttons["Fertig"])
        // Still no reviews due: practice changed nothing (R15.3).
        waitFor(app.buttons["Neue Wörter lernen"])

        // Vorwissen (R13): skip levels 1–2.
        tap(app.tabBars.buttons["Einstellungen"])
        let known = app.buttons["Vorwissen"]
        scrollTo(known, in: app)
        snap(app, "settings-known-section")
        tap(known)
        waitFor(app.buttons["Einstufungstest starten"])
        snap(app, "known-words")
        let level2 = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Level 2'")).firstMatch
        tap(level2)
        let skip = app.buttons["Level 1–2 überspringen"]
        waitFor(skip)
        snap(app, "known-level-2")
        tap(skip)
        let confirm = app.alerts.buttons["Überspringen"]
        waitFor(confirm)
        snap(app, "known-skip-confirm")
        confirm.tap()
        app.navigationBars.buttons.firstMatch.tap()
        snap(app, "known-words-after-skip")

        tap(app.tabBars.buttons["Start"])
        waitFor(app.staticTexts["Level 3 freigeschaltet!"])
        snap(app, "levelup-after-skip")
    }

    // MARK: - Helpers

    @MainActor private func launchFresh() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()
        return app
    }

    /// Taps the right or a wrong option and waits for the next question; after a wrong answer
    /// it taps "Weiter".
    @MainActor private func answerChoice(_ app: XCUIApplication, right: Bool, name: String) {
        let prompt = app.descendants(matching: .any)["question-prompt"].firstMatch
        let option = app.buttons[right ? "mc-option-correct" : "mc-option-other"].firstMatch
        wait(for: option, "exists == true AND isEnabled == true")
        waitFor(prompt)
        let promptText = prompt.label
        snap(app, name)
        option.tap()
        if !right { tap(app.buttons["Weiter"]) }
        wait(for: prompt, "exists == false OR label != %@", promptText)
    }

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        shotNumber += 1
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = String(format: "%02d-", shotNumber) + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func tap(_ element: XCUIElement, before name: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        waitFor(element, file: file, line: line)
        if let name { snap(XCUIApplication(), name) }
        element.tap()
    }

    @MainActor private func waitFor(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing: \(element)", file: file, line: line)
    }

    @MainActor private func wait(for element: XCUIElement, _ format: String, _ arguments: Any...) {
        let predicate = NSPredicate(format: format, argumentArray: arguments)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 10), .completed, "Timed out: \(format)")
    }

    @MainActor private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
    }
}
