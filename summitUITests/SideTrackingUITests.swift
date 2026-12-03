#if SUMMIT_SCREENSHOTS
import XCTest

final class SideTrackingUITests: XCTestCase {
    @MainActor private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-summit-screenshot-scenario", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        app.launch()
        XCTAssertTrue(app.descendants(matching:.any)["screenshot-ready-" + scenario].firstMatch.waitForExistence(timeout:20))
        return app
    }
    @MainActor private func reveal(_ field: XCUIElement,in app: XCUIApplication) {
        for _ in 0..<18 {
            let progress=app.staticTexts.matching(NSPredicate(format:"label MATCHES '[0-9]+ of [0-9]+ sets'")).firstMatch
            let form=app.textFields["Exercise name"].exists
            let top=progress.exists && !form ? progress.frame.maxY+20 : app.frame.minY+80
            let keyboard=app.keyboards.firstMatch
            let done=app.buttons["Done"].firstMatch
            let bottom=keyboard.exists ? min(keyboard.frame.minY-20,done.exists ? done.frame.minY-20 : keyboard.frame.minY-20) : app.frame.maxY-(form ? 90 : 15)
            if field.isHittable && field.frame.minY>top && field.frame.maxY<bottom { return }
            let direction:CGFloat=field.exists && field.frame.minY<top ? -1 : 1
            let middle=(top+bottom)/2; let step=min(120,(bottom-top)/3)
            app.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:app.frame.midX,dy:middle+direction*step/2)).press(forDuration:0.05,thenDragTo:app.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:app.frame.midX,dy:middle-direction*step/2)))
        }
        XCTAssertTrue(field.isHittable)
    }
    @MainActor private func capture(_ app: XCUIApplication,_ name: String) {
        let screenshot=app.screenshot()
        let shot=XCTAttachment(screenshot:screenshot); shot.name=name; shot.lifetime = .keepAlways; add(shot)
        try? screenshot.pngRepresentation.write(to:FileManager.default.temporaryDirectory.appendingPathComponent(name+".png"))
    }
    @MainActor private func setup(_ scenario:String,_ name:String,_ shot:String) {
        let app=launch(scenario)
        let field=app.textFields["Exercise name"]; XCTAssertTrue(field.waitForExistence(timeout:5))
        field.tap()
        if app.buttons["Continue"].waitForExistence(timeout:1) { app.buttons["Continue"].tap() }
        field.typeText(name)
        if app.buttons["Continue"].waitForExistence(timeout:1) { app.buttons["Continue"].tap() }
        if app.keyboards.firstMatch.exists { app.buttons["Done"].firstMatch.tap() }
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout:3))
        capture(app,shot+"-name")
        let selector=app.buttons["One side at a time"]; reveal(selector,in:app)
        XCTAssertTrue(selector.isSelected)
        let weight=app.textFields["Target weight in kg total"]; reveal(weight,in:app)
        XCTAssertEqual(weight.value as? String,name.contains("bench") ? "20" : "25")
        XCTAssertFalse(app.textFields[name+", set 1, reps each side"].exists)
        capture(app,shot+"-targets")
        XCTAssertTrue(app.buttons["Create exercise"].isEnabled)
    }
    @MainActor func testDumbbellSetup() { setup("side-create-dumbbell","Dumbbell bench press","side-setup-dumbbell") }
    @MainActor func testCableSetup() { setup("side-create-cable","Half-kneeling single-arm cable row","side-setup-cable") }
    @MainActor func testCableSessionAndAsymmetricResults() {
        let app=launch("side-session-cable")
        let name="Half-kneeling single-arm cable row"
        XCTAssertTrue(app.staticTexts["2 of 24 sets"].exists)
        let field=app.textFields[name+", set 1, reps each side"]
        XCTAssertTrue(field.waitForExistence(timeout:5)); XCTAssertEqual(field.value as? String,"12")
        capture(app,"side-live-cable")
        let different=app.buttons["Different sides for "+name+", set 1"]; reveal(different,in:app); different.tap()
        let right=app.textFields["Right reps"]; XCTAssertTrue(right.waitForExistence(timeout:5))
        XCTAssertEqual(right.value as? String,"12")
        XCTAssertEqual(app.textFields["Left reps"].value as? String,"12")
        capture(app,"side-details-equal")
        app.buttons["Done"].firstMatch.tap()
        XCTAssertEqual(field.value as? String,"12") // Inspection must not change the set.
        reveal(different,in:app); different.tap()
        right.tap(); right.press(forDuration:1)
        // Select all with the field's edit menu, then type the actual right-side result.
        if app.menuItems["Select All"].waitForExistence(timeout:1) { app.menuItems["Select All"].tap(); right.typeText("10") }
        else { right.typeText(XCUIKeyboardKey.delete.rawValue+XCUIKeyboardKey.delete.rawValue+"10") }
        app.buttons["Done typing"].firstMatch.tap()
        XCTAssertEqual(right.value as? String,"10")
        capture(app,"side-details-unequal")
        app.buttons["Done"].firstMatch.tap()
        let summary=app.buttons["Edit sides for "+name+", set 1"]
        XCTAssertTrue(summary.waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["2 of 24 sets"].exists)
        capture(app,"side-live-unequal")
    }
    @MainActor func testDumbbellSessionAndNewSet() {
        let app=launch("side-session-dumbbell")
        let name="Dumbbell wrist curl"
        capture(app,"side-live-dumbbell")
        let field=app.textFields[name+", set 3, reps each side"]; reveal(field,in:app)
        field.tap(); field.typeText("12"); app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["3 of 24 sets"].exists)
        XCTAssertEqual(field.value as? String,"12")
        capture(app,"side-live-dumbbell-recorded")
    }
    @MainActor func testPerSideAnalytics() {
        let app = launch("side-analytics")
        let title = app.staticTexts["Estimated 1RM · best side (kg)"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        for _ in 0..<8 where !title.isHittable { app.swipeUp() }
        XCTAssertTrue(title.isHittable)
        capture(app, "side-analytics")
    }
    @MainActor func testLargeTextSession() {
        let app=launch("side-session-large"); capture(app,"side-live-large-title")
        let field=app.textFields["Half-kneeling single-arm cable row, set 1, reps each side"]
        reveal(field,in:app); capture(app,"side-live-large-input")
    }
}
#endif
