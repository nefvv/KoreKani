import XCTest

/// The tab "Spiele" (R31) with the DEBUG profiles: closed after a long break ("comeback"), open when
/// nothing is due ("waiting"). Every game is played to its summary.
final class GamesUITests: XCTestCase {
    private var shotNumber = 0

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testClosedUntilTheReviewsAreDone() {
        let app = launch(profile: "comeback")
        waitFor(app.descendants(matching: .any)["games-locked"].firstMatch)
        XCTAssertFalse(app.buttons["game-sort"].firstMatch.isEnabled, "a locked game cannot be started")
        snap(app, "games-locked")
        tap(app.buttons["Zu den Wiederholungen"].firstMatch)
        waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
    }

    @MainActor func testSortAndGapText() {
        let app = launch(profile: "waiting")
        snap(app, "games-open")
        for game in ["game-sort", "game-cloze"] {
            start(game, in: app)
            waitFor(app.descendants(matching: .any)["question-prompt"].firstMatch)
            snap(app, "\(game)-1-question")
            // One wrong answer first, to see the explanation.
            tap(app.buttons["game-option-other"].firstMatch)
            waitFor(app.buttons["Weiter"].firstMatch)
            snap(app, "\(game)-2-wrong")
            app.buttons["Weiter"].firstMatch.tap()
            let done = app.buttons["game-done"].firstMatch
            for _ in 0..<40 where !done.exists {
                let next = app.buttons["Weiter"].firstMatch
                let right = app.buttons["game-option-correct"].firstMatch
                if next.exists, next.isHittable { next.tap() } else if right.exists, right.isEnabled { right.tap() }
                _ = done.waitForExistence(timeout: 0.7)
            }
            waitFor(done)
            snap(app, "\(game)-3-summary")
            done.tap()
        }
        let blossoms = app.descendants(matching: .any)["games-blossoms"].firstMatch
        waitFor(blossoms)
        XCTAssertFalse(blossoms.label.hasPrefix("0 "), "the games earned blossoms: \(blossoms.label)")
    }

    @MainActor func testLetterPuzzle() {
        let app = launch(profile: "waiting")
        start("game-jamo", in: app)
        let check = app.buttons["Prüfen"].firstMatch
        waitFor(check)
        snap(app, "game-jamo-1-start")
        tap(app.buttons["Tipp"].firstMatch)
        // The same six letters every time: a row is full after at most six of them.
        for row in 1...6 where app.buttons["Prüfen"].firstMatch.exists {
            for letter in ["ㅎ", "ㅏ", "ㄱ", "ㅅ", "ㅣ", "ㄴ"] where !check.isEnabled { app.buttons[letter].firstMatch.tap() }
            XCTAssertTrue(check.isEnabled, "the row is full")
            check.tap()
            if row == 2 { snap(app, "game-jamo-2-tries") }
        }
        tap(app.buttons["Weiter"].firstMatch)
        waitFor(app.buttons["game-done"].firstMatch)
        snap(app, "game-jamo-3-summary")
        app.buttons["game-again"].firstMatch.tap()
        waitFor(check)
        app.buttons["Beenden"].firstMatch.tap()
        waitFor(app.buttons["game-jamo"].firstMatch)
    }

    @MainActor func testWordSearch() {
        let app = launch(profile: "waiting")
        start("game-wordSearch", in: app)
        waitFor(app.buttons["Auflösen"].firstMatch)
        tap(app.buttons["Tipp"].firstMatch)
        snap(app, "game-search-1-hint")
        app.buttons["Auflösen"].firstMatch.tap()
        let confirm = app.alerts.buttons["Auflösen"].firstMatch
        let sheetConfirm = app.sheets.buttons["Auflösen"].firstMatch
        if confirm.waitForExistence(timeout: 3) { confirm.tap() } else if sheetConfirm.exists { sheetConfirm.tap() } else {
            // iOS shows a confirmation dialog as a popover: the last button with the name.
            let all = app.buttons.matching(identifier: "Auflösen")
            all.element(boundBy: all.count - 1).tap()
        }
        tap(app.buttons["Weiter"].firstMatch)
        waitFor(app.buttons["game-done"].firstMatch)
        snap(app, "game-search-3-summary")
    }

    // MARK: - Helpers

    @MainActor private func launch(profile: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-profile", profile, "-settings.autoPlayAudio", "NO"]
        app.launch()
        waitFor(app.tabBars.buttons["Spiele"], timeout: 60)
        app.tabBars.buttons["Spiele"].tap()
        waitFor(app.descendants(matching: .any)["games-blossoms"].firstMatch)
        return app
    }

    @MainActor private func start(_ game: String, in app: XCUIApplication) {
        let card = app.buttons[game].firstMatch
        waitFor(card)
        scrollTo(card, in: app)
        card.tap()
    }

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        shotNumber += 1
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
