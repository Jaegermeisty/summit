#if SUMMIT_SCREENSHOTS
import XCTest

final class SessionWorkoutEditingUITests: XCTestCase {
    @MainActor private func launch(_ scenario: String = "editing-session") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-summit-screenshot-scenario", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["screenshot-ready-" + scenario].firstMatch.waitForExistence(timeout: 20))
        return app
    }
    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        // The Stepper container itself has no hit point; its buttons do.
        let field = element.elementType == .stepper
            ? element.buttons.matching(NSPredicate(format: "identifier ENDSWITH 'Increment'")).firstMatch : element
        for _ in 0..<32 {
            let progress = app.staticTexts.matching(NSPredicate(format: "label MATCHES '[0-9]+ of [0-9]+ sets'")).firstMatch
            let inSheet = app.textFields["Exercise name"].exists || app.staticTexts["Use these changes next time?"].exists
            let top = progress.exists && !inSheet ? progress.frame.maxY + 20 : app.frame.minY + 80
            let keyboard = app.keyboards.firstMatch
            let done = app.buttons["Done"].firstMatch
            let bottom = keyboard.exists ? min(keyboard.frame.minY - 20, done.exists ? done.frame.minY - 20 : keyboard.frame.minY - 20)
                : app.frame.maxY - (inSheet ? 75 : 10)
            if field.isHittable && field.frame.minY >= top && field.frame.maxY <= bottom { return }
            // SwiftUI can report a zero frame for a control below the visible scroll area.
            let direction: CGFloat = field.exists && field.frame != .zero && field.frame.minY < top ? -1 : 1
            let middle = (top + bottom) / 2; let step = min(110,(bottom-top)/3)
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.minX + 12,dy: middle + direction*step/2))
            let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.minX + 12,dy: middle - direction*step/2))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(field.isHittable)
    }
    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
    @MainActor private func dismissKeyboardIntro(_ app: XCUIApplication) {
        let intro = app.buttons["Continue"]
        if intro.waitForExistence(timeout: 1) { intro.tap() }
    }
    @MainActor private func chooseChest(_ app: XCUIApplication) {
        let name = app.textFields["Exercise name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5)); name.tap(); dismissKeyboardIntro(app); name.typeText("Chest")
        dismissKeyboardIntro(app)
        if app.keyboards.firstMatch.exists { app.buttons["Done"].firstMatch.tap() }
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        let suggestion = app.buttons["Use Chest Press"]
        reveal(suggestion,in: app); suggestion.tap()
        if app.keyboards.firstMatch.exists { app.buttons["Done"].firstMatch.tap() }
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Last time"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.textFields["Chest Press, set 1, reps"].exists)
        reveal(app.textFields["Target weight in kg"],in: app)
        XCTAssertEqual(app.textFields["Target weight in kg"].value as? String,"60")
        XCTAssertEqual(app.steppers["planned-set-count"].value as? String, "2")
        capture(app,"editing-setup-chest")
    }
    @MainActor func testBlankReplacementAndCancel() {
        let app = launch()
        app.buttons["Replace Squat"].tap()
        XCTAssertTrue(app.staticTexts["Replace Squat"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.textFields["Squat, set 1, reps"].exists)
        app.buttons["Replace Squat"].tap(); chooseChest(app)
        app.buttons["Replace exercise"].tap()
        XCTAssertTrue(app.staticTexts["0 of 2 sets"].waitForExistence(timeout: 5))
        let result = app.textFields["Chest Press, set 1, reps"]
        XCTAssertTrue(result.exists); XCTAssertEqual(result.value as? String,"—")
        XCTAssertFalse(app.buttons["Replace Squat"].exists)
        capture(app,"editing-replaced-blank-card")
    }
    @MainActor func testRecordedReplacementAndSessionOnlyFinish() {
        let app = launch("editing-session-recorded")
        XCTAssertTrue(app.staticTexts["1 of 3 sets"].exists)
        app.buttons["Replace Squat"].tap()
        XCTAssertTrue(app.staticTexts["Recorded sets stay saved"].waitForExistence(timeout: 5))
        chooseChest(app); app.buttons["Replace exercise"].tap()
        XCTAssertTrue(app.staticTexts["Earlier in this session"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1 of 3 sets"].exists)
        XCTAssertFalse(app.textFields["Squat, set 1, reps"].exists)
        capture(app,"editing-earlier-results")
        app.buttons["Finish workout"].tap()
        XCTAssertTrue(app.staticTexts["Use these changes next time?"].waitForExistence(timeout: 5))
        reveal(app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Only this session' ")).firstMatch,in: app)
        XCTAssertTrue(app.staticTexts["Replaced Squat with Chest Press (2 sets)."].exists)
        capture(app,"editing-finish-session-only")
        app.buttons.matching(identifier: "Finish workout").allElementsBoundByIndex.last!.tap()
        XCTAssertTrue(app.staticTexts["Workout saved"].waitForExistence(timeout: 5))
    }
    @MainActor func testAdditionAndUpdateChoice() {
        let app = launch("editing-session-recorded")
        reveal(app.buttons["Add exercise"],in: app); app.buttons["Add exercise"].tap()
        chooseChest(app)
        app.buttons["Add exercise"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["1 of 5 sets"].waitForExistence(timeout: 5))
        app.buttons["Finish workout"].tap()
        let update = app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Update Legs' ")).firstMatch
        reveal(update,in: app); update.tap()
        XCTAssertTrue(app.staticTexts["Added Chest Press."].exists)
        capture(app,"editing-finish-update")
        app.buttons.matching(identifier: "Finish workout").allElementsBoundByIndex.last!.tap()
        XCTAssertTrue(app.staticTexts["Workout saved"].waitForExistence(timeout: 5))
    }
    @MainActor func testLargeTextReplacementSheetAndKeyboardDismissal() {
        let app = launch("editing-session-large")
        capture(app,"editing-large-card")
        app.buttons["Replace Squat"].tap()
        let name = app.textFields["Exercise name"]; XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); dismissKeyboardIntro(app); name.typeText("Smith Machine Squat")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3))
        let sets = app.steppers["planned-set-count"]
        reveal(sets,in: app)
        sets.buttons["planned-set-count-Increment"].tap()
        XCTAssertEqual(sets.value as? String, "4")
        sets.buttons["planned-set-count-Decrement"].tap()
        XCTAssertEqual(sets.value as? String, "3")
        capture(app,"editing-large-targets")
        app.buttons["Replace exercise"].tap()
        XCTAssertTrue(app.staticTexts["0 of 3 sets"].waitForExistence(timeout: 5))
    }
}
#endif
