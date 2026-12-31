import XCTest

/// Findings 5: the example sentence after a right answer, "Immer schreiben", and in the lesson quiz
/// and the placement test "Nochmal tippen" and "Synonym hinzufügen" (iPhone test, 2026-12-31).
final class Findings5UITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// R10.6, R5.11, R5.13: the first lesson quiz is typed. R7.9: a wrong answer that becomes a synonym is right.
    @MainActor func testAlwaysWriteInTheFirstLesson() {
        let app = launch(alwaysWrite: true)
        tap(app.buttons["Überspringen"])
        tap(app.buttons["Neue Wörter lernen"])
        for _ in 1...4 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Quiz starten"])
        let field = app.textFields.firstMatch
        waitFor(field)
        XCTAssertFalse(app.buttons["mc-option-correct"].exists)
        snap(app, "f5-lesson-typing")
        let prompt = app.descendants(matching: .any)["question-prompt"].firstMatch
        let first = prompt.label
        app.typeText("ganz falsch\n")
        retype(app, name: "f5-lesson")
        XCTAssertEqual(prompt.label, first)
        app.typeText("Eigenwort\n")
        tap(app.buttons["add-synonym"])
        let alert = app.alerts.firstMatch
        waitFor(alert.textFields.firstMatch)
        XCTAssertEqual(alert.textFields.firstMatch.value as? String, "Eigenwort")
        // The dialog keeps the keyboard although the answer field behind it wants it.
        app.typeText("e")
        XCTAssertEqual(alert.textFields.firstMatch.value as? String, "Eigenworte")
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        snap(app, "f5-lesson-synonym-dialog")
        alert.buttons["Hinzufügen"].tap()
        waitFor(app.descendants(matching: .any)["example-sentence"].firstMatch)
        waitFor(app.descendants(matching: .any)["synonym-note"].firstMatch)
        snap(app, "f5-lesson-synonym-accepted")
        scrollTo(app.buttons["Weiter"], in: app)
        app.buttons["Weiter"].tap()
        wait(for: prompt, "label != %@", first)
        // The next question can be typed at once.
        app.typeText("ganz falsch\n")
        waitFor(app.buttons["Nochmal tippen"])
    }

    /// R14.3: answers taken back do not count: two wrong ones would have ended level 1.
    @MainActor func testPlacementAnswersCanBeRetyped() {
        let app = launch(alwaysWrite: true)
        tap(app.buttons["Weiter"])
        tap(app.buttons["Weiter"])
        tap(app.buttons["Ich kenne schon Wörter – Einstufungstest"])
        tap(app.buttons["Test starten"].firstMatch)
        waitFor(app.staticTexts["Einstufungstest · Level 1"])
        waitFor(app.textFields.firstMatch)
        for number in 1...3 {
            app.typeText("ganz falsch\n")
            retype(app, name: "f5-placement-\(number)")
        }
        XCTAssertTrue(app.staticTexts["Einstufungstest · Level 1"].exists)
        app.typeText("ganz falsch\n")
        waitFor(app.buttons["Nochmal tippen"])
        XCTAssertFalse(app.buttons["add-synonym"].exists, "The test asks about words that may not be unlocked yet")
    }

    /// R5.13 after a multiple-choice answer, and the switch in Settings.
    @MainActor func testExampleSentenceAndSetting() {
        let app = launch(alwaysWrite: false)
        tap(app.buttons["Überspringen"])
        tap(app.buttons["Neue Wörter lernen"])
        for _ in 1...4 { tap(app.buttons["Weiter"]) }
        tap(app.buttons["Quiz starten"])
        tap(app.buttons["mc-option-correct"].firstMatch)
        waitFor(app.descendants(matching: .any)["example-sentence"].firstMatch)
        XCTAssertTrue(app.buttons["Weiter"].isHittable, "Weiter is on screen below the sentence")
        snap(app, "f5-example")
        tap(app.buttons["Weiter"])
        tap(app.buttons["Beenden"])
        openSettings("settings-learning", in: app)
        waitFor(app.switches["always-write-toggle"].firstMatch)
        snap(app, "f5-settings")
    }

    /// "Nochmal tippen" after a wrong answer: the same question with an empty field and the keyboard up.
    @MainActor private func retype(_ app: XCUIApplication, name: String) {
        let button = app.buttons["Nochmal tippen"]
        waitFor(button)
        scrollTo(button, in: app)
        snap(app, "\(name)-wrong")
        button.tap()
        waitFor(app.buttons["Prüfen"])
        XCTAssertFalse(button.exists)
        let field = app.textFields.firstMatch
        XCTAssertTrue(["", nil].contains(field.value as? String), "The field is empty: \(String(describing: field.value))")
        wait(for: field, "hasKeyboardFocus == true")
        snap(app, "\(name)-retype")
    }

    @MainActor private func launch(alwaysWrite: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-settings.autoPlayAudio", "NO", "-settings.alwaysWrite", alwaysWrite ? "YES" : "NO"]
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
