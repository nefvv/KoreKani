import XCTest

/// Findings 5: the example sentence after a right answer, "Immer schreiben", and "Als richtig werten"
/// in the lesson quiz and the placement test.
final class Findings5UITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// R10.6, R5.11, R5.13: the first lesson quiz is typed; a wrong answer can be overruled.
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
        overruleAndContinue(app, name: "f5-lesson")
        wait(for: prompt, "label != %@", first)
    }

    /// R14.3: overruling four typed answers passes level 1, which two wrong ones would have failed.
    @MainActor func testPlacementAnswersCanBeOverruled() {
        let app = launch(alwaysWrite: true)
        tap(app.buttons["Weiter"])
        tap(app.buttons["Weiter"])
        tap(app.buttons["Ich kenne schon Wörter – Einstufungstest"])
        tap(app.buttons["Test starten"].firstMatch)
        waitFor(app.staticTexts["Einstufungstest · Level 1"])
        for number in 1...4 {
            waitFor(app.textFields.firstMatch)
            app.typeText("ganz falsch\n")
            overruleAndContinue(app, name: "f5-placement-\(number)")
        }
        waitFor(app.staticTexts["Einstufungstest · Level 2"])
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

    @MainActor private func overruleAndContinue(_ app: XCUIApplication, name: String) {
        waitFor(app.buttons["Als richtig werten"])
        scrollTo(app.buttons["Als richtig werten"], in: app)
        snap(app, "\(name)-wrong")
        app.buttons["Als richtig werten"].tap()
        waitFor(app.descendants(matching: .any)["example-sentence"].firstMatch)
        XCTAssertFalse(app.buttons["Als richtig werten"].exists)
        snap(app, "\(name)-overruled")
        scrollTo(app.buttons["Weiter"], in: app)
        app.buttons["Weiter"].tap()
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
