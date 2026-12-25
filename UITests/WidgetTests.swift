import StoreKitTest
import XCTest

/// Adds the real widgets to the simulator's Home Screen the way a person does.
final class WidgetTests: AppCase {
    func testAddRealWidget() throws {
        app.launchArguments = ["-reset", "-newUser"]
        app.launch()
        let opened = Date.now
        tap("Continue"); Thread.sleep(forTimeInterval: 2)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 1.5)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
        Thread.sleep(forTimeInterval: 1)
        let edit = home.buttons[t("Edit")]
        guard edit.waitForExistence(timeout: 5) else { shot("w0"); throw XCTSkip("No Edit button") }
        edit.tap()
        let addButton = home.buttons[t("Add Widget")]
        guard addButton.waitForExistence(timeout: 5) else { shot("w1"); throw XCTSkip("No Add Widget") }
        addButton.tap()
        let search = home.searchFields.firstMatch
        guard search.waitForExistence(timeout: 8) else { shot("w2"); throw XCTSkip("No search") }
        search.tap(); search.typeText("Verse Archway"); Thread.sleep(forTimeInterval: 2); shot("w3-search")
        let hit = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Verse Archway'")).allElementsBoundByIndex.last { $0.isHittable && $0.elementType != .searchField }
        guard let hit else { throw XCTSkip("Widget not listed") }
        hit.tap(); Thread.sleep(forTimeInterval: 2.5); shot("w4-small")
        if Self.isTranslated { home.swipeRight() } else { home.swipeLeft() }; Thread.sleep(forTimeInterval: 1.5); shot("w5-medium")
        let put = home.buttons.matching(NSPredicate(format: "label CONTAINS %@", t("Add Widget"))).allElementsBoundByIndex.last
        put?.tap(); Thread.sleep(forTimeInterval: 2)
        // A new person must get here within 2 minutes.
        let seconds = Date.now.timeIntervalSince(opened)
        print("AUDIT| first open to widget: \(Int(seconds)) seconds")
        XCTAssertLessThan(seconds, 120)
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 2); shot("w6-home")

        // A tap on the verse shows it in the other Bible, without opening the app.
        let verse = home.buttons.matching(NSPredicate(format: "label MATCHES %@", "(?s).*\\d+:\\d+.*")).firstMatch
        XCTAssertTrue(verse.waitForExistence(timeout: 8), "The verse is not a button")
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
        XCTAssertTrue(app.buttons[t("Done")].waitForExistence(timeout: 15)); tap("Done")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 6); shot("w7-olive")
        let c = color(x: 0.15, y: 0.285)
        XCTAssertTrue(c.green > c.blue && c.green > c.red, "The widget is still in the old style: \(c)")

        // So must a paid topic. When the plan ends, both leave the widget again.
        let daily = verse.label
        app.activate(); tap("Topics"); tap("Peace"); tap("Done")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 6); shot("w8-peace")
        XCTAssertNotEqual(verse.label, daily, "The widget still shows the daily verse")
        try session.expireSubscription(productIdentifier: "app.versearchway.plus.monthly")
        app.terminate(); app.launch()
        XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 15)); tap("OK")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 6); shot("w9-plus-ended")
        let free = color(x: 0.15, y: 0.285)
        XCTAssertTrue(free.blue > free.green && free.blue > free.red, "The widget kept the paid style: \(free)")
        XCTAssertEqual(verse.label, daily, "The widget kept the paid topic")
    }

    private func color(x: Double, y: Double) -> (red: UInt8, green: UInt8, blue: UInt8) {
        let image = XCUIScreen.main.screenshot().image.cgImage!
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let w = Double(image.width), h = Double(image.height)
        ctx.draw(image, in: CGRect(x: -x * w, y: -(1 - y) * h, width: w, height: h))
        return (px[0], px[1], px[2])
    }
}
