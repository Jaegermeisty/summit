#if SUMMIT_SCREENSHOTS
import XCTest

final class AppStoreCaptureTests: XCTestCase {
    @MainActor func capture(_ scenario: String, name: String, scroll: Int = 0, free: Bool = false) {
        let app = XCUIApplication()
        app.launchArguments = ["-summit-screenshot-scenario", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_GB"]
        if free { app.launchArguments.append("-summit-screenshot-free") }
        app.launchEnvironment["TZ"] = "Europe/Oslo"
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.descendants(matching: .any)["screenshot-ready-" + scenario].firstMatch.waitForExistence(timeout: 15))
        for _ in 0..<scroll { app.swipeUp() }
        if scroll > 0 { Thread.sleep(forTimeInterval: 1.2) } // Allow the native scroll indicator to fade.
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.terminate()
    }
    @MainActor func test01Home() { capture("home", name: "01-home") }
    @MainActor func test02Session() { capture("session", name: "02-session") }
    @MainActor func test03Overview() { capture("overview", name: "03-overview") }
    @MainActor func test04Routine() { capture("routine", name: "04-routine") }
    @MainActor func test05Exercise() { capture("exercise", name: "05-exercise", scroll: 3) }
    @MainActor func test06History() { capture("history", name: "06-history") }
    @MainActor func test07Plan() { capture("plan", name: "support-plan") }
    @MainActor func test08HistoryDetail() { capture("history-detail", name: "support-history-detail") }
    @MainActor func test09FreeAnalytics() { capture("overview", name: "qa-free-analytics", free: true) }
}
#endif
