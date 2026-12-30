import XCTest

/// Helpers shared by all UI tests.
extension XCTestCase {
    /// Waits up to `timeout` seconds for the element to exist; records a failure otherwise.
    @MainActor func waitFor(_ element: XCUIElement, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing: \(element)", file: file, line: line)
    }

    @MainActor func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        waitFor(element, file: file, line: line)
        element.tap()
    }

    /// Waits until the predicate `format` (with `arguments`) holds for the element.
    @MainActor func wait(for element: XCUIElement, _ format: String, _ arguments: Any...) {
        let predicate = NSPredicate(format: format, argumentArray: arguments)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 10), .completed, "Timed out: \(format)")
    }

    /// Opens a level's word list from the grid of the Wörter tab (R7.1); the tab must be showing.
    @MainActor func openLevel(_ level: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let tile = app.buttons["level-tile-\(level)"].firstMatch
        waitFor(tile, file: file, line: line)
        scrollTo(tile, in: app)
        tile.tap()
        waitFor(app.cells.firstMatch, file: file, line: line)
    }

    /// Opens a topic page of the settings (R32), e.g. "settings-data". Each tab keeps its page, so it
    /// may first have to go back to the list of topics.
    @MainActor func openSettings(_ topic: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        tap(app.tabBars.buttons["Einstellungen"], file: file, line: line)
        let row = app.descendants(matching: .any)[topic].firstMatch
        // At large text the list only knows the rows on screen, so a missing row does not mean another page.
        let back = app.navigationBars.buttons.firstMatch
        if !row.waitForExistence(timeout: 3), back.exists { back.tap() }
        _ = row.waitForExistence(timeout: 2)
        scrollTo(row, in: app)
        waitFor(row, file: file, line: line)
        row.tap()
    }

    /// Swipes up until the element is hittable (at most `maxSwipes` times).
    @MainActor func scrollTo(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 6) {
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
    }
}
