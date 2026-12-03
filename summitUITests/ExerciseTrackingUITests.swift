#if SUMMIT_SCREENSHOTS
import XCTest

/// Runs only against the screenshots bundle's isolated in-memory data.
final class ExerciseTrackingUITests: XCTestCase {
    @MainActor private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-summit-screenshot-scenario", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["screenshot-ready-" + scenario].firstMatch.waitForExistence(timeout: 20))
        return app
    }

    @MainActor private func reveal(_ field: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 {
            let progress = app.staticTexts.matching(NSPredicate(format: "label MATCHES '[0-9]+ of [0-9]+ sets'")).firstMatch
            let top = progress.exists ? progress.frame.maxY + 26 : app.frame.minY + 80
            let bottom = app.keyboards.firstMatch.exists ? app.keyboards.firstMatch.frame.minY - 20 : app.frame.maxY - 80
            if field.isHittable && field.frame.minY > top && field.frame.maxY < bottom { return }
            let middle = (top + bottom) / 2
            let step = min(100, (bottom - top) / 3)
            let direction: CGFloat = field.frame.minY < top ? -1 : 1
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: middle + direction * step / 2))
            let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: middle - direction * step / 2))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(field.isHittable)
    }

    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    @MainActor func testDistanceRecordingUpdatesProgressAndHistory() {
        let app = launch("tracking-session")
        XCTAssertTrue(app.staticTexts["0 of 9 sets"].exists)
        let distance = app.textFields["Farmer's carry, set 1, distance in metres"]
        XCTAssertTrue(distance.waitForExistence(timeout: 10))
        capture(app, "tracking-distance-card")
        reveal(distance, in: app)
        distance.tap(); distance.typeText("23.5")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1 of 9 sets"].exists)
        XCTAssertEqual(distance.value as? String, "23.5")
        reveal(app.buttons["Farmer's carry history"], in: app)
        app.buttons["Farmer's carry history"].tap()
        XCTAssertTrue(app.staticTexts["Last completed workout"].waitForExistence(timeout: 5))
        capture(app, "tracking-distance-history")
        app.buttons["Done"].firstMatch.tap()
        app.buttons["Finish workout"].tap()
        XCTAssertTrue(app.buttons.matching(identifier: "Finish workout").allElementsBoundByIndex.last!.waitForExistence(timeout: 5))
        app.buttons.matching(identifier: "Finish workout").allElementsBoundByIndex.last!.tap()
        XCTAssertTrue(app.staticTexts["Workout saved"].waitForExistence(timeout: 5))
    }

    @MainActor func testManualDurationRecordsOneSet() {
        let app = launch("tracking-session")
        app.swipeUp()
        let plank = app.staticTexts["Plank"]
        XCTAssertTrue(plank.waitForExistence(timeout: 5)); reveal(plank, in: app); plank.tap()
        let minutes = app.textFields["Plank, set 1, minutes"]
        reveal(minutes, in: app)
        minutes.tap(); minutes.typeText("1")
        let seconds = app.textFields["Plank, set 1, seconds"]
        reveal(seconds, in: app)
        seconds.tap()
        seconds.typeText("30")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1 of 9 sets"].exists)
        XCTAssertEqual(minutes.value as? String, "1")
        XCTAssertEqual(seconds.value as? String, "30")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        capture(app, "tracking-time-card")
    }

    @MainActor func testSetupUsesAppropriateTargets() {
        let app = launch("tracking-edit")
        XCTAssertTrue(app.textFields["Target distance in metres"].exists)
        capture(app, "tracking-edit-distance")
        app.buttons["Total"].tap()
        let totalWeight = app.textFields["Target weight in kg total"]
        reveal(totalWeight, in: app)
        XCTAssertEqual(totalWeight.value as? String, "50")
        app.swipeDown()
        app.buttons["Per hand"].tap()
        let handWeight = app.textFields["Target weight in kg per hand"]
        reveal(handWeight, in: app)
        XCTAssertEqual(handWeight.value as? String, "25")
        app.swipeDown()
        app.buttons["Time"].tap()
        XCTAssertTrue(app.textFields["Target duration, minutes"].exists)
        XCTAssertFalse(app.textFields["Target distance in metres"].exists)
        app.textFields["Target duration, seconds"].tap()
        app.textFields["Target duration, seconds"].typeText("45")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Save changes"].isEnabled)
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        capture(app, "tracking-edit-time")
    }

    @MainActor func testAnalyticsAndCompletedHistory() {
        let app = launch("tracking-analytics")
        XCTAssertTrue(app.buttons["Distance"].waitForExistence(timeout: 10))
        for _ in 0..<4 where !app.buttons["Distance"].isHittable { app.swipeUp() }
        app.buttons["Distance"].tap()
        XCTAssertTrue(app.buttons["Weight filter"].waitForExistence(timeout: 10))
        for _ in 0..<4 where !app.buttons["Weight filter"].isHittable { app.swipeUp() }
        capture(app, "tracking-analytics")
        app.buttons["Weight filter"].tap()
        app.buttons["All weights"].tap()
        XCTAssertTrue(app.staticTexts["All weights · loads can differ between points"].exists)
        app.terminate()
        let history = launch("tracking-history")
        XCTAssertTrue(history.staticTexts["9"].exists)
        capture(history, "tracking-completed-history")
    }

    @MainActor func testLargeTextAndCreationLayout() {
        let app = launch("tracking-session-large")
        capture(app, "tracking-large-text")
        let distance = app.textFields["Farmer's carry, set 1, distance in metres"]
        for _ in 0..<4 where !distance.isHittable { app.swipeUp() }
        XCTAssertTrue(distance.isHittable)
        capture(app, "tracking-large-text-input")
        app.terminate()
        let create = launch("tracking-create")
        create.buttons["Distance"].tap()
        XCTAssertTrue(create.textFields["Target distance in metres"].exists)
        capture(create, "tracking-create-distance")
    }
}
#endif
