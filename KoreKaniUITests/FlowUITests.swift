import XCTest

/// The end-to-end walkthrough (T7.2) and screenshots of the other screens.
///
/// Every test launches with `-uitest-reset` (DEBUG, `UITestLaunch` in the app): empty in-memory
/// progress, wiped settings, onboarding not done, clock offset 0. Under that argument the
/// multiple-choice options are identified as `mc-option-correct` / `mc-option-other`.
/// Each step attaches a screenshot ("01-onboarding-1", …) kept in the result bundle.
final class FlowUITests: XCTestCase {
    private var shotNumber = 0

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - Walkthrough

    @MainActor func testWalkthroughLessonAndFirstReview() {
        let app = launchFresh()

        // Onboarding (R1): three pages.
        snap(app, "onboarding-1")
        tap(app.buttons["Weiter"])
        snap(app, "onboarding-2")
        tap(app.buttons["Weiter"])
        snap(app, "onboarding-3")
        tap(app.buttons["Los geht's"])

        // Home: lessons first (R2.1).
        let learn = app.buttons["Neue Wörter lernen"]
        waitFor(learn)
        snap(app, "home-start")
        tap(learn)

        // Five lesson cards (R4.3, R4.4).
        for card in 1...5 {
            waitFor(app.staticTexts["Wort \(card) von 5"])
            snap(app, "lesson-card-\(card)")
            tap(card < 5 ? app.buttons["Weiter"] : app.buttons["Quiz starten"])
        }

        // Lesson quiz (R4.5): every answer correct; the cover closes after the last one.
        answerAllCorrectly(app, count: 5, name: "lesson-quiz")

        waitFor(app.tabBars.buttons["Start"])
        waitFor(learn)
        snap(app, "home-after-lesson")

        // Stage groups expand to per-stage counts (Keimling I–IV); VoiceOver value says so.
        let seedling = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Keimling'")).firstMatch
        for _ in 0..<3 where !seedling.isHittable { app.swipeUp() }
        waitFor(seedling)
        tap(seedling)
        waitFor(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Keimling IV'")).firstMatch)
        app.swipeUp()
        snap(app, "home-stages-expanded")
        tap(seedling)
        app.swipeDown()

        // Debug: +8 h makes the five stage-1 words due (4 h interval).
        tap(app.tabBars.buttons["Einstellungen"])
        snap(app, "settings")
        let debug = app.buttons["Debug"]
        scrollTo(debug, in: app)
        tap(debug)
        let plus8 = app.buttons["+8 Stunden"]
        waitFor(plus8)
        snap(app, "debug")
        tap(plus8)
        waitFor(app.staticTexts["8 h"])
        snap(app, "debug-after-8h")

        // Reviews (R5): multiple choice at stage 1.
        tap(app.tabBars.buttons["Start"])
        let review = app.buttons["Wiederholen"]
        waitFor(review)
        snap(app, "home-reviews-due")
        tap(review)
        answerAllCorrectly(app, count: 5, name: "review")

        // Summary (R5.10).
        waitFor(app.staticTexts["Aufgestiegen"])
        snap(app, "review-summary")
        tap(app.buttons["Fertig"])
        waitFor(learn)
        snap(app, "home-end")
    }

    // MARK: - Other screens

    @MainActor func testWordsSettingsAndLevelUpScreens() {
        let app = launchFresh()
        tap(app.buttons["Überspringen"])
        waitFor(app.buttons["Neue Wörter lernen"])

        // Wörter tab and one word (R7).
        tap(app.tabBars.buttons["Wörter"])
        let firstWord = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "안녕하세요")).firstMatch
        waitFor(firstWord)
        snap(app, "words-list")
        tap(firstWord)
        waitFor(app.navigationBars.buttons.firstMatch)
        snap(app, "word-detail")
        app.swipeUp()
        snap(app, "word-detail-scrolled")

        // Einstellungen (R8).
        tap(app.tabBars.buttons["Einstellungen"])
        snap(app, "settings-top")
        app.swipeUp()
        snap(app, "settings-bottom")

        // Debug: unlock level 2, then the level-up sheet on Home (R3.3).
        let debug = app.buttons["Debug"]
        scrollTo(debug, in: app)
        tap(debug)
        let unlock = app.buttons["Nächstes Level freischalten"]
        waitFor(unlock)
        tap(unlock)
        snap(app, "debug-unlocked")
        tap(app.tabBars.buttons["Start"])
        let levelUpTitle = app.staticTexts["Level 2 freigeschaltet!"]
        waitFor(levelUpTitle)
        snap(app, "levelup-sheet")
        // Swipe the sheet down from its top edge (the content is a scroll view).
        let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        top.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        wait(for: levelUpTitle, "exists == false")
        let learn = app.buttons["Neue Wörter lernen"]
        waitFor(learn)
        snap(app, "home-level-2")

        // A wrong answer in the lesson quiz: the red feedback waits for "Weiter" (R4.6, R6.7).
        tap(learn)
        for _ in 1...4 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Quiz starten"])
        tap(app.buttons["mc-option-other"].firstMatch)
        waitFor(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Leider falsch")).firstMatch)
        snap(app, "lesson-quiz-wrong")
        tap(app.buttons["Weiter"])
        waitFor(app.buttons["mc-option-correct"])
        snap(app, "lesson-quiz-after-wrong")

        // One correct answer, then leave mid-quiz (T6.3): only that word is saved (62 → 61 new).
        answerAllCorrectly(app, count: 1, name: "lesson-quiz-one-right")
        tap(app.buttons["Beenden"])
        waitFor(learn)
        waitFor(app.staticTexts["61 neue Wörter bereit"])
        snap(app, "home-after-ended-lesson")
    }

    // MARK: - Helpers

    @MainActor private func launchFresh() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()
        return app
    }

    /// Answers `count` multiple-choice questions with the right option, with a screenshot of each
    /// question and its feedback, and waits until the next question (or the end) is on screen.
    @MainActor private func answerAllCorrectly(_ app: XCUIApplication, count: Int, name: String) {
        let prompt = app.descendants(matching: .any)["question-prompt"].firstMatch
        for number in 1...count {
            let correct = app.buttons["mc-option-correct"].firstMatch
            wait(for: correct, "exists == true AND isEnabled == true")
            waitFor(prompt)
            let promptText = prompt.label
            snap(app, "\(name)-\(number)-question")
            correct.tap()
            // `tap()` returns after the 0.6 s auto-continue on most questions; the last one still
            // shows "Richtig!" while the cover closes or the summary comes in.
            if number == count { snap(app, "\(name)-\(number)-correct") }
            wait(for: prompt, "exists == false OR label != %@", promptText)
        }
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
