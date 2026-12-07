import XCTest

/// Drives the real Messages app in the simulator to check the extension end to end.
/// Screenshots at each step are kept as attachments in the .xcresult.
/// Needs network (Apple Maps routing and Open-Meteo).
final class MessagesFlowTests: XCTestCase {
    let messages = XCUIApplication(bundleIdentifier: "com.apple.MobileSMS")

    override func setUp() {
        continueAfterFailure = false
    }

    func attach(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    func openWeatherBubbles() {
        messages.launch()
        let thread = messages.cells.containing(.staticText, identifier: "+1 (888) 555-1212").firstMatch
        XCTAssertTrue(thread.waitForExistence(timeout: 10), "sample conversation missing")
        thread.tap()
        if messages.buttons["Continue"].waitForExistence(timeout: 2) { messages.buttons["Continue"].tap() }
        messages.buttons["add"].tap()

        let app = messages.staticTexts["Weather Bubbles"]
        if !app.waitForExistence(timeout: 3) || !app.isHittable {
            // The apps menu scrolls; drag inside it (a swipe dismisses it).
            let from = messages.staticTexts["Check In"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let to = messages.staticTexts["Camera"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.05, thenDragTo: to)
        }
        XCTAssertTrue(app.waitForExistence(timeout: 5), "Weather Bubbles not in the Messages apps menu")
        app.tap()
    }

    /// Checks what automation can see: the extension is listed in the Messages apps menu and its
    /// process launches when tapped. Messages hosts the extension's view out of process, and in the
    /// iOS 27.2 simulator the drawer doesn't appear under XCUITest (the extension goes
    /// visible then hidden within about a second), so the drawer and send flow are checked by hand.
    func testExtensionIsListedAndLaunches() throws {
        openWeatherBubbles()
        let ext = XCUIApplication(bundleIdentifier: "dev.weatherbubbles.app.messages")
        let launched = NSPredicate { _, _ in ext.state != .notRunning && ext.state != .unknown }
        expectation(for: launched, evaluatedWith: nil)
        waitForExpectations(timeout: 10)
        attach("after_opening_extension")
    }
}
