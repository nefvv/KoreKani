import XCTest

/// The owner's crash report: fresh install, onboarding, the first lesson, then "Letzte Lektionen
/// üben" with right and wrong answers until the summary.
final class PracticeAfterFirstLessonsTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testPracticeRightAndWrongAfterFirstLesson() {
        run(autoPlay: false)
    }

    /// Same path with "Aussprache automatisch abspielen" on (the Simulator has a ko-KR voice).
    @MainActor func testPracticeWithAutoPlay() {
        run(autoPlay: true)
    }

    /// Leaves the lesson quiz after one word: practice then has a single word.
    @MainActor func testPracticeWithOneWord() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()
        tap(app.buttons["Überspringen"])
        tap(app.buttons["Neue Wörter lernen"])
        for _ in 1...4 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Quiz starten"])
        answer(app, right: true)
        tap(app.buttons["Beenden"])
        let practice = app.buttons["Letzte Lektionen üben (1 Wort)"]
        for _ in 0..<6 where !(practice.exists && practice.isHittable) { app.swipeUp() }
        tap(practice)
        answer(app, right: false)
        answer(app, right: false)
        answer(app, right: true)
        XCTAssertTrue(app.staticTexts["Beim Üben bleiben die Stufen unverändert."].waitForExistence(timeout: 10))
    }

    @MainActor private func run(autoPlay: Bool) {
        let app = XCUIApplication()
        // Auto-play is on by default (R16.3); the argument domain reaches the UI-test defaults suite.
        app.launchArguments = ["-uitest-reset", "-settings.autoPlayAudio", autoPlay ? "YES" : "NO"]
        app.launch()

        tap(app.buttons["Weiter"])
        tap(app.buttons["Weiter"])
        tap(app.buttons["Los geht's"])

        tap(app.buttons["Neue Wörter lernen"])
        for _ in 1...4 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Quiz starten"])
        for _ in 1...5 { answer(app, right: true) }

        let practice = app.buttons["Letzte Lektionen üben (5 Wörter)"]
        for _ in 0..<6 where !(practice.exists && practice.isHittable) { app.swipeUp() }
        tap(practice)

        // Right, wrong, right, wrong, then right until the summary; typed questions are answered
        // wrongly with text.
        var number = 0
        while !app.staticTexts["Beim Üben bleiben die Stufen unverändert."].exists, number < 30 {
            let field = app.textFields.firstMatch
            if field.exists {
                field.typeText("ganz falsch\n")
                tap(app.buttons["Weiter"])
            } else if app.buttons["mc-option-correct"].firstMatch.waitForExistence(timeout: 3) {
                answer(app, right: number % 2 == 0)
            }
            number += 1
        }
        XCTAssertTrue(app.staticTexts["Beim Üben bleiben die Stufen unverändert."].waitForExistence(timeout: 10))
        tap(app.buttons["Fertig"])
        XCTAssertTrue(app.buttons["Neue Wörter lernen"].waitForExistence(timeout: 10))
    }

    @MainActor private func answer(_ app: XCUIApplication, right: Bool) {
        let prompt = app.descendants(matching: .any)["question-prompt"].firstMatch
        let option = app.buttons[right ? "mc-option-correct" : "mc-option-other"].firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 10))
        let text = prompt.label
        option.tap()
        if !right { tap(app.buttons["Weiter"]) }
        let gone = NSPredicate(format: "exists == false OR label != %@", text)
        _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: gone, object: prompt)], timeout: 10)
    }

    @MainActor private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing: \(element)")
        element.tap()
    }
}
