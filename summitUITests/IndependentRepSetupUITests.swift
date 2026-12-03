#if SUMMIT_SCREENSHOTS
import XCTest

final class IndependentRepSetupUITests: XCTestCase {
    @MainActor private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-summit-screenshot-scenario", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["screenshot-ready-" + scenario].firstMatch.waitForExistence(timeout: 20))
        return app
    }
    @MainActor private func reveal(_ field: XCUIElement, app: XCUIApplication) {
        for _ in 0..<16 {
            let progress = app.staticTexts.matching(NSPredicate(format: "label MATCHES '[0-9]+ of [0-9]+ sets'")).firstMatch
            let top = progress.exists && !app.textFields["Exercise name"].exists ? progress.frame.maxY + 20 : app.frame.minY + 100
            let bottom = app.keyboards.firstMatch.exists ? app.keyboards.firstMatch.frame.minY - 50 : app.frame.maxY - 100
            if field.isHittable && field.frame.minY > top && field.frame.maxY < bottom { return }
            let direction: CGFloat = field.exists && field.frame.minY < top ? -1 : 1
            let middle = (top + bottom) / 2
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: middle + direction * 60))
            let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: middle - direction * 60))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(field.isHittable)
    }
    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
        try? app.screenshot().pngRepresentation.write(to: FileManager.default.temporaryDirectory.appendingPathComponent(name + ".png"))
    }
    @MainActor func testWeightAndRepsSetupAndHelp() {
        let app = launch("independent-create")
        let name = app.textFields["Exercise name"]; name.tap(); name.typeText("Incline dumbbell press")
        if app.buttons["Continue"].waitForExistence(timeout: 1) { app.buttons["Continue"].tap() }
        if app.keyboards.firstMatch.exists { app.buttons["Done"].firstMatch.tap() }
        let weight = app.textFields["Target weight in kg per dumbbell"]; reveal(weight, app: app)
        XCTAssertEqual(weight.value as? String, "18")
        let help = app.buttons["About recording reps"]; reveal(help, app: app)
        capture(app, "independent-setup")
        help.tap()
        XCTAssertTrue(app.alerts["How do you perform the reps?"].waitForExistence(timeout: 3))
        capture(app, "independent-help")
        app.alerts.buttons["OK"].tap()
        let total = app.buttons["Total"]; reveal(total, app: app); total.tap()
        let totalWeight = app.textFields["Target weight in kg total"]; reveal(totalWeight, app: app)
        XCTAssertEqual(totalWeight.value as? String, "36")
        let perDumbbell = app.buttons["Per dumbbell"]; reveal(perDumbbell, app: app); perDumbbell.tap()
        reveal(weight, app: app); XCTAssertEqual(weight.value as? String, "18")
        XCTAssertTrue(app.buttons["Create exercise"].isEnabled)
    }
    @MainActor func testIndependentSidesAreBlankAndCompleteOnlyAfterBoth() {
        let app = launch("independent-session")
        let left = app.textFields["Bulgarian split squat, set 1, left reps"]
        let right = app.textFields["Bulgarian split squat, set 1, right reps"]
        reveal(left, app: app)
        XCTAssertEqual(left.value as? String, "—"); XCTAssertEqual(right.value as? String, "—")
        capture(app, "independent-session-blank")
        left.tap(); left.typeText("8"); app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["0 of 24 sets"].exists)
        reveal(right, app: app); right.tap(); right.typeText("7"); app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1 of 24 sets"].exists)
        XCTAssertEqual(left.value as? String, "8"); XCTAssertEqual(right.value as? String, "7")
        capture(app, "independent-session-recorded")
    }
    @MainActor func testTogetherUsesOneRepInput() {
        let app = launch("independent-session")
        let header = app.buttons["Incline dumbbell press"]; reveal(header, app: app); header.tap()
        let reps = app.textFields["Incline dumbbell press, set 1, reps"]; reveal(reps, app: app)
        XCTAssertTrue(reps.exists)
        XCTAssertFalse(app.textFields["Incline dumbbell press, set 1, left reps"].exists)
        reps.tap(); reps.typeText("8"); app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1 of 24 sets"].exists)
        capture(app, "independent-together")
    }
    @MainActor func testUnifiedExerciseAnalytics() {
        let app = launch("independent-analytics")
        let title = app.staticTexts["Estimated 1RM (kg)"]
        reveal(title, app: app)
        XCTAssertTrue(title.exists)
        XCTAssertFalse(app.staticTexts["Estimated 1RM · best side (kg)"].exists)
        capture(app, "independent-analytics")
    }
    @MainActor func testLargeTextSetupAndSession() {
        let app = launch("independent-session-large")
        let left = app.textFields["Bulgarian split squat, set 1, left reps"]
        reveal(left, app: app); capture(app, "independent-session-large")
        app.terminate()
        let setup = launch("independent-create-large")
        let name = setup.textFields["Exercise name"]; name.tap(); name.typeText("Incline dumbbell press")
        if setup.buttons["Continue"].waitForExistence(timeout: 1) { setup.buttons["Continue"].tap() }
        if setup.keyboards.firstMatch.exists { setup.buttons["Done"].firstMatch.tap() }
        let help = setup.buttons["About recording reps"]; reveal(help, app: setup)
        capture(setup, "independent-setup-large")
    }
}
#endif
