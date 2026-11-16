import XCTest

/// The app launches with its persistent store (no reset argument). The walkthrough is `FlowUITests`.
final class LaunchTests: XCTestCase {
    @MainActor func testLaunch() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    }
}
