import XCTest

/// The app launches. The full flow test (T7.2) comes later.
final class LaunchTests: XCTestCase {
    @MainActor func testLaunch() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    }
}
