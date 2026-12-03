#if SUMMIT_SCREENSHOTS
import XCTest

final class SetRemovalUITests: XCTestCase {
    @MainActor private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-summit-screenshot-scenario", "side-session-dumbbell", "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launch()
        XCTAssertTrue(app.staticTexts["2 of 24 sets"].waitForExistence(timeout: 20))
        return app
    }
    @MainActor private func reveal(_ field: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<20 {
            let top = app.staticTexts["2 of 24 sets"].exists ? app.staticTexts["2 of 24 sets"].frame.maxY + 15 : 90
            if field.isHittable && field.frame.minY > top && field.frame.maxY < app.frame.maxY - 20 { return }
            let direction: CGFloat = field.exists && field.frame != .zero && field.frame.minY < top ? -1 : 1
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 20, dy: app.frame.midY + direction * 70))
            start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 20, dy: app.frame.midY - direction * 70)))
        }
        XCTAssertTrue(field.isHittable)
    }
    @MainActor private func swipeSet(_ number: Int, in app: XCUIApplication) {
        let field = app.textFields["Dumbbell wrist curl, set \(number), reps each side"]
        reveal(field, in: app)
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.maxX - 90, dy: field.frame.midY))
        let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 70, dy: field.frame.midY))
        start.press(forDuration: 0.1, thenDragTo: end)
        let remove = app.buttons["Remove Dumbbell wrist curl, set \(number)"]
        XCTAssertTrue(remove.waitForExistence(timeout: 3)); remove.tap()
    }
    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
    @MainActor func testEmptyRemovalUndoAndFinishSummary() {
        let app = launch()
        swipeSet(3, in: app)
        XCTAssertTrue(app.staticTexts["2 of 23 sets"].exists)
        XCTAssertFalse(app.alerts["Remove recorded set?"].exists)
        let undo = app.buttons["Undo set removal from Dumbbell wrist curl"]
        reveal(undo, in: app); capture(app, "set-removed-with-undo"); undo.tap()
        XCTAssertTrue(app.staticTexts["2 of 24 sets"].exists)
        XCTAssertTrue(app.textFields["Dumbbell wrist curl, set 3, reps each side"].exists)
        swipeSet(3, in: app)
        app.buttons["Finish workout"].tap()
        XCTAssertTrue(app.staticTexts["Use these changes next time?"].waitForExistence(timeout: 5))
        let summary = app.staticTexts["Removed one set from Dumbbell wrist curl."]
        reveal(summary, in: app); XCTAssertTrue(summary.exists); capture(app, "set-removal-finish-summary")
        app.buttons.matching(identifier: "Finish workout").allElementsBoundByIndex.last!.tap()
        XCTAssertTrue(app.staticTexts["Workout saved"].waitForExistence(timeout: 5))
    }
    @MainActor func testRecordedRemovalRequiresConfirmationAndRenumbers() {
        let app = launch()
        let title = app.staticTexts["Set 1"].firstMatch; reveal(title, in: app)
        title.press(forDuration: 1)
        app.buttons["Remove set"].tap()
        XCTAssertTrue(app.alerts["Remove recorded set?"].waitForExistence(timeout: 3))
        app.alerts.buttons["Keep set"].tap()
        XCTAssertTrue(app.staticTexts["2 of 24 sets"].exists)
        swipeSet(1, in: app)
        app.alerts.buttons["Remove set"].tap()
        XCTAssertTrue(app.staticTexts["1 of 23 sets"].exists)
        XCTAssertEqual(app.textFields["Dumbbell wrist curl, set 1, reps each side"].value as? String, "11")
        let undo = app.buttons["Undo set removal from Dumbbell wrist curl"]
        reveal(undo, in: app); undo.tap()
        XCTAssertTrue(app.staticTexts["2 of 24 sets"].exists)
        XCTAssertEqual(app.textFields["Dumbbell wrist curl, set 1, reps each side"].value as? String, "12")
    }
}
#endif
