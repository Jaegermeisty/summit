#if SUMMIT_SCREENSHOTS
import XCTest

/// Native captures of the current analytics; only fixture data differs.
final class MeasuredAnalyticsPreviewTests: XCTestCase {
    @MainActor private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-summit-screenshot-scenario", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["screenshot-ready-" + scenario].firstMatch.waitForExistence(timeout: 20))
        let target = scenario == "measured-distance" ? app.buttons["Volume"] : app.buttons["Weight filter"]
        XCTAssertTrue(target.waitForExistence(timeout: 10))
        for _ in 0..<8 {
            let filter = target
            if filter.isHittable && filter.frame.minY < 250 { break }
            app.swipeUp()
        }
        return app
    }
    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
        try? screenshot.pngRepresentation.write(to: FileManager.default.temporaryDirectory.appendingPathComponent(name + ".png"))
    }
    @MainActor func testDistanceProgressViews() {
        let app = launch("measured-distance")
        XCTAssertTrue(app.staticTexts["Best set · carry volume"].exists)
        XCTAssertTrue(app.staticTexts["Total carry volume: 59,400 kg·m"].exists)
        capture(app, "carry-volume")
        app.buttons["Weight"].tap()
        app.buttons["Distance filter"].tap(); app.buttons["40 m"].tap()
        XCTAssertTrue(app.staticTexts["Latest: 60 kg"].exists)
        capture(app, "weight-at-40m")
        app.buttons["Distance"].tap()
        app.buttons["Weight filter"].tap(); app.buttons["60 kg total"].tap()
        XCTAssertTrue(app.staticTexts["Total distance: 420 m"].exists)
        capture(app, "distance-at-60kg")
        app.buttons["Weight filter"].tap(); app.buttons["All weights"].tap()
        XCTAssertTrue(app.staticTexts["Total distance: 1,080 m"].exists)
    }
    @MainActor func testPlankTimeAnalytics() {
        let app = launch("measured-time")
        XCTAssertTrue(app.staticTexts["Longest timed set"].exists)
        XCTAssertTrue(app.staticTexts["Total time: 19:00"].exists)
        capture(app, "time-plank")
    }
}
#endif
