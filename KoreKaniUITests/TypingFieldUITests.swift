import XCTest

/// Screenshots of a typing question (`typing-<variant>-<n>`): light and a large Dynamic
/// Type size, to check the answer field's size and contrast by eye.
final class TypingFieldUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testLight() { run("light", []) }
    @MainActor func testLargeText() { run("large", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]) }

    @MainActor private func run(_ name: String, _ extra: [String]) {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset", "-profile", "steady", "-settings.autoPlayAudio", "NO"] + extra
        app.launch()
        let review = app.buttons["Wiederholen"]
        XCTAssertTrue(review.waitForExistence(timeout: 90))
        review.tap()
        var shots = 0
        for _ in 0..<30 where shots < 2 {
            let deadline = Date().addingTimeInterval(15)
            var kind = "?"
            while Date() < deadline {
                if app.keyboards.firstMatch.exists { kind = "T"; break }
                if app.buttons["mc-option-correct"].exists { kind = "M"; break }
                if app.buttons["Prüfen"].exists { kind = "S"; break }
                if app.buttons["Weiter"].exists { kind = "W"; break }
            }
            switch kind {
            case "T":
                shots += 1
                snap(app, "typing-\(name)-\(shots)-empty")
                app.typeText("Haus")
                if shots == 1 { snap(app, "typing-\(name)-\(shots)-typed") }
                app.typeText("\n")
                _ = app.buttons["Weiter"].waitForExistence(timeout: 3)
            case "M":
                app.buttons["mc-option-correct"].tap()
                _ = app.buttons["Weiter"].waitForExistence(timeout: 3)
            case "S":
                app.buttons.allElementsBoundByIndex.first { $0.label.count == 1 && $0.isHittable }?.tap()
                app.buttons["Prüfen"].tap()
                _ = app.buttons["Weiter"].waitForExistence(timeout: 3)
            default:
                break
            }
            if app.buttons["Weiter"].exists, app.buttons["Weiter"].isHittable { app.buttons["Weiter"].tap() }
        }
        XCTAssertGreaterThan(shots, 0, "no typing question reached")
    }

    @MainActor private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
