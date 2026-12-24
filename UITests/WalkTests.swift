import StoreKitTest
import XCTest

/// Walks the app in the order of the approved workflow and keeps a picture of every screen.
final class WalkTests: XCTestCase {
    private var session: SKTestSession!
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        session = try SKTestSession(configurationFileNamed: "Plus")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        app = XCUIApplication()
    }

    override func tearDown() { session.clearTransactions() }

    private func start(_ args: String...) {
        app.terminate()
        app.launchArguments = args + ["-date", "2026-12-24 09:41"]
        app.launch()
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.7)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 8), "No button: \(name)", file: file, line: line)
        if b.exists { b.tap() }
    }

    private func back() { app.navigationBars.buttons.firstMatch.tap() }

    func testFirstDayAndFreeUse() {
        start("-reset")
        shot("01-welcome")
        tap("World English Bible"); tap("King James"); tap("Continue"); shot("02-steps")
        tap("I’ve added it"); shot("07-today")
        tap("Share"); shot("08-share"); tap("Copy the words"); tap("Close")
        tap("Settings"); shot("10-settings")
        tap("Add to Home Screen"); shot("10b-home-steps"); back()
        tap("Privacy policy"); shot("10c-privacy"); back(); back()
        tap("Styles"); shot("15a-styles-free"); tap("Coral"); shot("15b-locked-style"); tap("Close"); back()
        tap("Reminder"); shot("16a-reminder-free"); back()
        XCTAssertTrue(app.staticTexts["Luke 2:10"].exists || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Luke 2:10'")).firstMatch.exists)
    }

    func testBuyingPlus() {
        start("-reset", "-skipWelcome")
        tap("Topics"); shot("11-topics-free")
        tap("Peace"); shot("12-plus")
        tap("$39.99"); shot("12b-plus-once"); tap("$19.99")
        tap("Open everything")
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 15), "Back on Topics after paying")
        XCTAssertTrue(app.buttons["Peace"].isSelected)
        shot("14-topic-on")
        tap("Done"); shot("14b-today-topic")
        tap("Styles"); tap("Olive"); shot("15-styles"); tap("Done"); shot("15c-today-olive")
        tap("Reminder"); app.switches.firstMatch.switches.firstMatch.tap(); 
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout: 6) { shot("16-permission"); allow.tap() }
        shot("17-reminder"); back()
        tap("Settings"); shot("10d-settings-plus")
    }

    func testPlusEnded() {
        start("-reset", "-skipWelcome", "-wasPlus", "yearly", "-topic", "Peace", "-style", "Rose")
        XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10))
        shot("21-ended"); tap("OK"); shot("21b-free-again")
    }

    func testStylesLongVerseAndLargeText() {
        start("-reset", "-skipWelcome", "-plus", "lifetime", "-style", "Night", "-topic", "Grief"); shot("30-night")
        start("-reset", "-skipWelcome", "-plus", "lifetime", "-style", "Gold", "-topic", "Hope", "-bible", "web"); shot("31-gold")
        app.terminate()
        app.launchArguments = ["-reset", "-skipWelcome", "-date", "2026-12-24 09:41", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch(); shot("32-large-text-today")
        tap("Topics"); shot("33-large-text-topics"); tap("Peace"); shot("34-large-text-plus")
    }
}

/// Adds the real widgets to the simulator's Home Screen the way a person does.
final class WidgetTests: XCTestCase {
    func testAddRealWidget() throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["-reset", "-skipWelcome"]
        app.launch()
        Thread.sleep(forTimeInterval: 2)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func shot(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 1.5)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
        Thread.sleep(forTimeInterval: 1)
        let edit = home.buttons["Edit"]
        guard edit.waitForExistence(timeout: 5) else { shot("w0"); throw XCTSkip("No Edit button") }
        edit.tap()
        let addButton = home.buttons["Add Widget"]
        guard addButton.waitForExistence(timeout: 5) else { shot("w1"); throw XCTSkip("No Add Widget") }
        addButton.tap()
        let search = home.searchFields.firstMatch
        guard search.waitForExistence(timeout: 8) else { shot("w2"); throw XCTSkip("No search") }
        search.tap(); search.typeText("Verse Archway"); Thread.sleep(forTimeInterval: 2); shot("w3-search")
        let hit = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Verse Archway'")).allElementsBoundByIndex.last { $0.isHittable && $0.elementType != .searchField }
        guard let hit else { throw XCTSkip("Widget not listed") }
        hit.tap(); Thread.sleep(forTimeInterval: 2.5); shot("w4-small")
        home.swipeLeft(); Thread.sleep(forTimeInterval: 1.5); shot("w5-medium")
        let put = home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).allElementsBoundByIndex.last
        put?.tap(); Thread.sleep(forTimeInterval: 2)
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 2); shot("w6-home")
    }
}
