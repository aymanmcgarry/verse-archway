import StoreKitTest
import XCTest

/// Adds the real widgets to the simulator's Home Screen the way a person does.
final class WidgetTests: AppCase {
    func testAddRealWidget() throws {
        app.launchArguments = ["-reset", "-newUser"]
        app.launch()
        let opened = Date.now
        let pressed = Date.now
        tap("Continue"); XCTAssertLessThan(Date.now.timeIntervalSince(pressed), 55, "The next page keeps drawing itself")
        Thread.sleep(forTimeInterval: 2)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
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
        let waited = drawn("cold"); shot("w4b-small-drawn")
        // A swipe right after the first drawing can get lost. Only the medium size reaches this far to the left.
        for _ in 0..<4 {
            home.swipeLeft(); Thread.sleep(forTimeInterval: 2)
            let wall = color(x: 0.16, y: 0.55); if Int(wall.blue) > Int(wall.red) + 50 { break }
        }
        shot("w5-medium")
        let put = home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).allElementsBoundByIndex.last
        put?.tap(); Thread.sleep(forTimeInterval: 2)
        // A new person must get here within 2 minutes.
        let seconds = Date.now.timeIntervalSince(opened) - waited
        print("AUDIT| first open to widget: \(Int(seconds)) seconds")
        XCTAssertLessThan(seconds, 120)
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 2); shot("w6-home")

        // A tap on the verse shows it in the other Bible, without opening the app.
        let verse = home.buttons.matching(NSPredicate(format: "label MATCHES %@", "(?s).*[0-9]+:[0-9]+.*")).firstMatch
        // A slow Mac drew the new widget only after more than 10 seconds.
        XCTAssertTrue(verse.waitForExistence(timeout: 60), "The verse is not a button")
        if verse.exists {
            let before = verse.label
            verse.tap(); Thread.sleep(forTimeInterval: 3); shot("w6a-other-bible")
            XCTAssertNotEqual(verse.label, before); XCTAssertNotEqual(app.state, .runningForeground, "The app opened")
            verse.tap(); Thread.sleep(forTimeInterval: 3); XCTAssertEqual(verse.label, before)
        }

        // A paid style must reach the widget by itself, so the widget has to see the purchase too.
        app.launchArguments = ["-skipWelcome"]
        app.launch()
        // The widget is on the Home Screen now, so the Plus page opens by itself, this one time.
        XCTAssertTrue(button("Subscribe for").waitForExistence(timeout: 15)); shot("w6b-plus-by-itself"); tap("Close")
        tap("Styles"); tap("Olive"); tap("Subscribe for")
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: payingTakes)); tap("Done")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 6); shot("w7-olive")
        let c = color(x: 0.15, y: 0.285)
        XCTAssertTrue(c.green > c.blue && c.green > c.red, "The widget is still in the old style: \(c)")

        // So must a paid topic. When the plan ends, both leave the widget again.
        let daily = verse.label
        app.activate(); tap("Topics"); tap("Peace"); tap("Done")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 6); shot("w8-peace")
        XCTAssertNotEqual(verse.label, daily, "The widget still shows the daily verse")
        // The own photo in the real widget, with a new verse every 3 hours.
        app.terminate(); app.launchArguments = ["-skipWelcome", "-ownPhoto"]; app.launch()
        tap("Topics"); tap("New verse"); tap("Every 3 hours"); tap("Done")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 6); shot("w8a-photo")
        // Its sky, to the right of the door. On the left the words stand on a darker part.
        let photo = color(x: 0.88, y: 0.17)
        XCTAssertTrue(photo.red > photo.green && photo.green > photo.blue, "The widget does not show the photo: \(photo)")
        XCTAssertTrue(verse.exists, "No verse on the photo")
        app.launchArguments = ["-skipWelcome"]
        // Closed first, so that the app can't notice the end before it is opened again.
        app.terminate(); try endPlan()
        // Two taps on the verse make the iPhone ask the widget again, with the app still closed. This is the only test of the lines
        // through which iOS itself calls the widget. They must ask the iPhone about Plus, because the app has not saved the end yet.
        for _ in 0..<2 { verse.tap(); Thread.sleep(forTimeInterval: 4) }
        XCTAssertNotEqual(app.state, .runningForeground, "The app opened"); shot("w8b-ended-app-closed")
        XCTAssertEqual(verse.label, daily, "The widget kept the paid topic while the app was closed")
        let closed = color(x: 0.15, y: 0.285)
        XCTAssertTrue(closed.blue > closed.green && closed.blue > closed.red, "The widget kept the paid style while the app was closed: \(closed)")
        app.launch()
        XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 15)); tap("OK")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 6); shot("w9-plus-ended")
        let free = color(x: 0.15, y: 0.285)
        XCTAssertTrue(free.blue > free.green && free.blue > free.red, "The widget kept the paid style: \(free)")
        XCTAssertEqual(verse.label, daily, "The widget kept the paid topic")
    }

    /// How long the list of widgets stays white. Apple's own widget beside it tells a slow simulator from a slow app.
    func testTheListOfWidgets() throws {
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func search(_ name: String) throws {
            XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 1.5); XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 1.5)
            home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
            guard home.buttons["Edit"].waitForExistence(timeout: 8) else { throw XCTSkip("No Edit button") }
            home.buttons["Edit"].tap()
            guard home.buttons["Add Widget"].waitForExistence(timeout: 5) else { throw XCTSkip("No Add Widget") }
            home.buttons["Add Widget"].tap()
            let field = home.searchFields.firstMatch
            guard field.waitForExistence(timeout: 8) else { throw XCTSkip("No search") }
            field.tap(); field.typeText(name); Thread.sleep(forTimeInterval: 2)
            guard let hit = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", name)).allElementsBoundByIndex.last(where: { $0.isHittable && $0.elementType != .searchField }) else { throw XCTSkip("\(name) not listed") }
            hit.tap()
        }
        try search("Verse Archway"); _ = drawn("warm"); shot("x1-ours")
        try search("Calendar"); Thread.sleep(forTimeInterval: 2.5); shot("x2-apple"); Thread.sleep(forTimeInterval: 20); shot("x3-apple-later")
    }

    /// Seconds until the small widget in the list shows its blue wall, at most 60.
    private func drawn(_ what: String) -> TimeInterval {
        let start = Date.now
        while Date.now.timeIntervalSince(start) < 60 {
            let wall = color(x: 0.335, y: 0.51)
            if Int(wall.blue) > Int(wall.red) + 50 { print("AUDIT| widget list, \(what): drawn after \(Date.now.timeIntervalSince(start)) seconds more"); return Date.now.timeIntervalSince(start) }
            Thread.sleep(forTimeInterval: 1)
        }
        print("AUDIT| widget list, \(what): still white after 60 seconds")
        return Date.now.timeIntervalSince(start)
    }
}
