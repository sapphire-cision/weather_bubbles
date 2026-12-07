import XCTest

/// Scripted walkthrough of the host app for a short demo recording. Record the simulator with
/// `xcrun simctl io <device> recordVideo` while it runs; the test writes the moment the plan
/// finishes loading to $DEMO_MARK_FILE (epoch seconds) so the clip can be trimmed to start there
/// (pass it as TEST_RUNNER_DEMO_MARK_FILE to xcodebuild).
/// Uses the public demo route (Navarro to Mendocino Headlands). Needs network.
final class DemoWalkthroughTests: XCTestCase {
    func testDemoWalkthrough() throws {
        let app = XCUIApplication()
        app.launch()

        let loaded = app.sliders.firstMatch
        XCTAssertTrue(loaded.waitForExistence(timeout: 60), "plan didn't load")
        if let path = ProcessInfo.processInfo.environment["DEMO_MARK_FILE"] {
            try? String(Date().timeIntervalSince1970).write(toFile: path, atomically: true, encoding: .utf8)
        }
        sleep(4) // map with bubbles, the band, and both time cards

        app.swipeUp() // bring the departure strip and slider into view
        sleep(2)

        // Scrub through today and into tomorrow so the wet stretches shift.
        for v in stride(from: 0.04, through: 0.36, by: 0.04) {
            loaded.adjust(toNormalizedSliderPosition: v)
            usleep(500_000)
        }
        sleep(1)

        let best = app.buttons.containing(.staticText, identifier: "Tap to switch").firstMatch
        if best.waitForExistence(timeout: 3) {
            best.tap()
            XCTAssertTrue(app.staticTexts["✓ In the best window"].waitForExistence(timeout: 5))
        }
        sleep(2)

        app.swipeDown() // back to the map at the best time
        sleep(4)
    }

    /// Scrubs the departure slider across a wet period and back, so the route band changes
    /// from Dry to Showers/Rain and back. Pass the slider range (normalized 0...1) as
    /// TEST_RUNNER_DEMO_SCRUB="from,to"; pick it from the live forecast before recording.
    func testRainScrub() throws {
        let env = ProcessInfo.processInfo.environment
        let range = (env["DEMO_SCRUB"] ?? "").split(separator: ",").compactMap { Double($0) }
        guard range.count == 2, range[0] < range[1] else {
            throw XCTSkip("set TEST_RUNNER_DEMO_SCRUB=from,to (normalized slider positions)")
        }
        let app = XCUIApplication()
        app.launch()
        let slider = app.sliders.firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 60), "plan didn't load")
        if let path = env["DEMO_MARK_FILE"] {
            try? String(Date().timeIntervalSince1970).write(toFile: path, atomically: true, encoding: .utf8)
        }
        // Scroll so the route band and the slider share the screen (swipe on text, not the map).
        app.staticTexts["When are you leaving?"].swipeUp()
        sleep(2)
        let steps = 14
        let positions = (0...steps).map { range[0] + (range[1] - range[0]) * Double($0) / Double(steps) }
        slider.adjust(toNormalizedSliderPosition: range[0])
        sleep(2)
        for v in positions { slider.adjust(toNormalizedSliderPosition: v); usleep(600_000) }
        sleep(1)
        for v in positions.reversed() { slider.adjust(toNormalizedSliderPosition: v); usleep(450_000) }
        sleep(2)
    }
}
