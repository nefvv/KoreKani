import XCTest

/// Saving and loading the progress (R27), difficult words (R26) and listening questions (R25).
final class ProgressToolsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The whole way through the system's file picker: save, reset, load, everything is back.
    @MainActor func testBackupSurvivesAReset() {
        let app = launch(profile: "firstWeek")
        openSettings("settings-data", in: app)
        let save = app.buttons["backup-save"].firstMatch
        scrollTo(save, in: app, maxSwipes: 12)
        snap(app, "backup-1-section")
        save.tap()
        // The system's picker follows the Simulator's language, so use its identifiers.
        let confirm = app.buttons["DOCPicker.actionButton"].firstMatch
        waitFor(confirm, timeout: 30)
        snap(app, "backup-2-picker")
        confirm.tap()
        // Only when an earlier run saved a file on the same day.
        let replace = app.alerts.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ersetzen' OR label BEGINSWITH 'Replace' OR label BEGINSWITH '置き換え'")).firstMatch
        if replace.waitForExistence(timeout: 3) { replace.tap() }
        waitFor(app.staticTexts["Fortschritt gesichert."], timeout: 20)
        snap(app, "backup-3-saved")

        let reset = app.buttons["Fortschritt zurücksetzen"].firstMatch
        scrollTo(reset, in: app)
        reset.tap()
        tap(app.alerts.buttons["Weiter"])
        tap(app.alerts.buttons["Endgültig zurücksetzen"])
        tap(app.tabBars.buttons["Start"])
        XCTAssertFalse(app.buttons["Wiederholen"].exists, "The reset left no reviews")
        // The tab still shows "Daten & Sicherung".
        tap(app.tabBars.buttons["Einstellungen"])

        let load = app.buttons["backup-load"].firstMatch
        scrollTo(load, in: app, maxSwipes: 12)
        load.tap()
        let file = app.cells.containing(NSPredicate(format: "label CONTAINS 'KoreKani-Sicherung'")).firstMatch
        waitFor(file, timeout: 30)
        snap(app, "backup-4-choose")
        file.tap()
        // Some system versions open the file on the tap, others want the button too.
        let open = app.buttons["DOCPicker.actionButton"].firstMatch
        if open.waitForExistence(timeout: 3), open.isHittable { open.tap() }
        waitFor(app.alerts.buttons["Ersetzen"], timeout: 20)
        snap(app, "backup-5-confirm")
        app.alerts.buttons["Ersetzen"].tap()
        waitFor(app.staticTexts["Sicherung geladen."], timeout: 30)
        tap(app.tabBars.buttons["Start"])
        waitFor(app.buttons["Wiederholen"])
        snap(app, "backup-6-back")
    }

    /// R26.2: the list on "Fortschritt", all words, a word's detail, and the practice session.
    @MainActor func testDifficultWords() {
        let app = launch(profile: "steady")
        let card = app.buttons["progress-card"].firstMatch
        scrollTo(card, in: app)
        card.tap()
        let practice = app.buttons["difficult-practice"].firstMatch
        scrollTo(practice, in: app, maxSwipes: 8)
        snap(app, "difficult-1-card")
        tap(app.buttons["difficult-all"].firstMatch)
        waitFor(app.navigationBars["Schwierige Wörter"])
        snap(app, "difficult-2-all")
        app.cells.firstMatch.tap()
        waitFor(app.navigationBars.buttons["Schwierige Wörter"])
        app.navigationBars.buttons["Schwierige Wörter"].tap()
        waitFor(app.navigationBars["Schwierige Wörter"])
        app.navigationBars.buttons.firstMatch.tap()
        tap(practice)
        waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
        snap(app, "difficult-3-practice")
    }

    /// R25: the word is hidden, "Wort zeigen" shows it, and the answer is judged as usual.
    @MainActor func testListeningQuestion() {
        let app = launch(profile: "steady", extra: ["-settings.listening", "YES"])
        tap(app.buttons["Wiederholen"])
        let play = app.buttons["listening-play"].firstMatch
        let prompt = app.descendants(matching: .any)["question-prompt"].firstMatch
        XCTAssertTrue(answerUntil(play, in: app), "No listening question came up")
        XCTAssertFalse(prompt.exists)
        snap(app, "listening-1-hidden")
        play.tap()
        XCTAssertFalse(prompt.exists, "Listening again does not show the word")
        let answers = app.buttons["mc-option-correct"].firstMatch
        let place = answers.exists ? answers.frame : nil
        app.buttons["listening-show"].firstMatch.tap()
        waitFor(prompt)
        XCTAssertFalse(app.buttons["listening-show"].exists)
        if let place { XCTAssertEqual(answers.frame, place, "The answers stay where they are") }
        snap(app, "listening-2-shown")
    }

    /// R28: the example sentence with a gap, answered with tiles and by keyboard; the gap is filled afterwards.
    @MainActor func testGapSentence() {
        for (name, input) in [("tiles", "tiles"), ("keyboard", "keyboard")] {
            let app = launch(profile: "steady", extra: ["-settings.koreanInput", input])
            tap(app.buttons["Wiederholen"])
            let sentence = app.descendants(matching: .any)["cloze-sentence"].firstMatch
            XCTAssertTrue(answerUntil(sentence, in: app), "No gap sentence came up")
            XCTAssertTrue(sentence.label.contains("Lücke"), "VoiceOver hears the gap: \(sentence.label)")
            // The keyboard slides in.
            _ = app.keyboards.firstMatch.waitForExistence(timeout: 3)
            snap(app, "gap-\(name)-1-open")
            let top = sentence.frame.minY
            let textsBefore = app.staticTexts.allElementsBoundByIndex.map(\.label)
            if app.textFields.firstMatch.exists {
                app.typeText("가\n")
            } else {
                app.buttons.allElementsBoundByIndex.first { $0.label.count == 1 && $0.isHittable }?.tap()
                app.buttons["Prüfen"].tap()
            }
            if app.buttons["Weiter"].waitForExistence(timeout: 5) {
                XCTAssertFalse(sentence.label.contains("Lücke"), "The gap is filled after the answer")
                XCTAssertFalse(textsBefore.contains(sentence.label), "The answer was already on the page, unseen")
                XCTAssertLessThanOrEqual(sentence.frame.minY, top + 1, "The sentence does not jump down")
            }
            snap(app, "gap-\(name)-2-answered")
            app.terminate()
        }
    }

    /// Answers anything until `element` shows (at most 25 questions).
    @MainActor private func answerUntil(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        let prompt = app.descendants(matching: .any)["question-prompt"].firstMatch
        for _ in 0..<25 {
            let deadline = Date(timeIntervalSinceNow: 10)
            while Date() < deadline, !element.exists, !prompt.exists { usleep(100_000) }
            if element.exists { return true }
            if app.buttons["mc-option-correct"].exists {
                app.buttons["mc-option-correct"].firstMatch.tap()
            } else if app.textFields.firstMatch.exists {
                app.typeText("xq\n")
            } else {
                app.buttons.allElementsBoundByIndex.first { $0.label.count == 1 && $0.isHittable }?.tap()
                app.buttons["Prüfen"].tap()
            }
            // Tiles in the wrong script or another word's meaning ask again; then there is no "Weiter".
            guard app.buttons["Weiter"].waitForExistence(timeout: 5) else { continue }
            scrollTo(app.buttons["Weiter"], in: app, maxSwipes: 2)
            app.buttons["Weiter"].tap()
        }
        return element.exists
    }

    @MainActor private func launch(profile: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-profile", profile, "-settings.autoPlayAudio", "NO"] + extra
        app.launch()
        waitFor(app.tabBars.buttons["Start"], timeout: 60)
        return app
    }

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
