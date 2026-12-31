import StoreKitTest
import XCTest

/// Starts the app with test purchases, presses buttons and keeps pictures.
class AppCase: XCTestCase {
    var session: SKTestSession!
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        session = try SKTestSession(configurationFileNamed: "Plus")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        app = XCUIApplication()
    }

    override func tearDown() { session?.clearTransactions() }

    /// Starts on Christmas Eve unless another date is given.
    func start(_ args: String..., date: String = "2026-12-24 09:41") {
        app.terminate()
        app.launchArguments = args + ["-date", date]
        app.launch()
    }

    func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.7)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    func button(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// What was tapped shows on the user's own verse first. The prices are one page further.
    func toPrices() {
        let go = app.buttons["Get it with Plus"]
        for _ in 0..<40 {
            if app.buttons["Restore"].exists { return }
            if go.exists { go.tap(); return }
            Thread.sleep(forTimeInterval: 0.25)
        }
    }

    func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        if name.hasPrefix("Subscribe for") || name.hasPrefix("$") { toPrices() }
        let b = button(name)
        // With very large text the end of a list is made only when it comes into view.
        if !b.waitForExistence(timeout: 8) { for _ in 0..<6 where !b.exists { app.swipeUp() } }
        XCTAssertTrue(b.exists, "No button: \(name)", file: file, line: line)
        guard b.exists else { return }
        // On an iPhone Duo a row whose middle is below the screen's edge also counts as one that can be pressed.
        for _ in 0..<4 where !b.isHittable || b.frame.midY > app.frame.maxY - 10 { app.swipeUp() }
        b.tap()
    }

    /// To the Home Screen. In the iPhone Duo simulator the Home button did nothing on Dec 29, 2026, so there another app comes to the front.
    func leave() {
        XCUIDevice.shared.press(.home)
        let gone = NSPredicate { app, _ in (app as! XCUIApplication).state != .runningForeground }
        if XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: gone, object: app)], timeout: 5) != .completed {
            print("AUDIT| The Home button did nothing, opened Settings instead")
            XCUIApplication(bundleIdentifier: "com.apple.Preferences").activate()
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: gone, object: app)], timeout: 15), .completed, "The app is still in front")
        }
    }

    func back() {
        // On an iPhone Duo the button is beside the page, not in the bar above it.
        let named = app.buttons["BackButton"].firstMatch, arrow = named.exists ? named : app.navigationBars.buttons.firstMatch
        let page = app.navigationBars[app.navigationBars.firstMatch.identifier]
        arrow.tap()
        // Once, on Dec 26, 2026, the iPhone showed the press and did nothing. A person would press again, and the summary tells about it.
        if !page.waitForNonExistence(timeout: 4) {
            print("AUDIT| Back did nothing on \(page.identifier), pressed again")
            arrow.tap()
            XCTAssertTrue(page.waitForNonExistence(timeout: 8), "Back does not work")
        }
    }

    func color(x: Double, y: Double) -> (red: UInt8, green: UInt8, blue: UInt8) {
        let image = XCUIScreen.main.screenshot().image.cgImage!
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let w = Double(image.width), h = Double(image.height)
        ctx.draw(image, in: CGRect(x: -x * w, y: -(1 - y) * h, width: w, height: h))
        return (px[0], px[1], px[2])
    }

    /// Wall, words and small words of each style, written here again so a mix-up in the app can't hide itself.
    private static let looks: [String: [Int]] = [
        "Cobalt": [0x2412C4, 0x23104F, 0x5A22D6], "Coral": [0xB30F3C, 0x4A0A1C, 0xB01238], "Olive": [0x003B3A, 0x032F2C, 0x006A58],
        "Night": [0x070B33, 0x1A1038, 0x6A1F10], "Rose": [0x5C0A4A, 0x4A0838, 0xA0126C], "Gold": [0x7A3300, 0x4A2000, 0x8F4200],
    ]

    /// Looks at the colors that are really on the screen. All must come from one style. `page` is false where the app's own page lies around the picture.
    func checkLook(_ style: String, _ place: String, page: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        Thread.sleep(forTimeInterval: 1)
        let image = XCUIScreen.main.screenshot().image.cgImage!, w = image.width, h = image.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        px.withUnsafeMutableBytes {
            CGContext(data: $0.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        var colors: [Int: Int] = [:], all = 0
        for y in stride(from: 0, to: h, by: 3) {
            for x in stride(from: 0, to: w, by: 3) {
                let i = (y * w + x) * 4
                colors[Int(px[i]) << 16 | Int(px[i + 1]) << 8 | Int(px[i + 2]), default: 0] += 1; all += 1
            }
        }
        func share(_ color: Int) -> Double {
            let near = colors.filter { c, _ in [16, 8, 0].allSatisfy { abs((c >> $0 & 255) - (color >> $0 & 255)) <= 6 } }
            return Double(near.values.reduce(0, +)) / Double(all) * 100
        }
        for (name, look) in Self.looks {
            let wall = share(look[0]), words = share(look[1]), small = share(look[2])
            let found = "\(place), \(name): wall \(wall)%, words \(words)%, small words \(small)%"
            if name == style {
                XCTAssertTrue(wall > 0.8 && words > 0.05 && small > 0.004, "Not in \(style). \(found)", file: file, line: line)
            } else {
                XCTAssertTrue(wall < 0.1 && (words < 0.1 || !page), "Should be \(style). \(found)", file: file, line: line)
            }
        }
    }

    /// The verse on Today, with its place in the Bible.
    var verseOnToday: String {
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(?s).*[0-9]+:[0-9]+.*")).firstMatch.label
    }

    /// Scrolls to the end of a page. Its last words must stand above the buttons that stay in place.
    func checkEnd(_ words: String, above name: String, size: String = "", file: StaticString = #filePath, line: UInt = #line) {
        let last = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        var before = CGRect.null
        // At the largest letters the buttons fill the middle of a small screen, so the finger starts above them.
        let window = app.frame, start = max(160, button(name).frame.minY - 30)
        func point(_ y: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.midX, dy: y)) }
        for _ in 0..<15 {
            point(start).press(forDuration: 0.05, thenDragTo: point(80))
            guard last.exists else { continue }
            if last.frame == before { break }
            before = last.frame
        }
        shot("70-end-\(name)\(size)")
        // Before iOS 26 nothing blurs what scrolls under the title, so the bar must be plain page color.
        let bar = app.navigationBars.firstMatch.frame
        if #unavailable(iOS 26) {
            for x in stride(from: 0.02, through: 0.98, by: 0.08) {
                let c = color(x: x, y: Double(bar.maxY - 3) / Double(app.frame.height))
                XCTAssertTrue(c.red > 225 && c.green > 220 && c.blue > 240, "The page shows under the title at \(name): \(c)", file: file, line: line)
            }
        }
        guard last.exists, button(name).exists else { return XCTFail("Not found: \(words), or \(name)", file: file, line: line) }
        XCTAssertLessThanOrEqual(last.frame.maxY, button(name).frame.minY, "\(words) is under \(name)", file: file, line: line)
    }

    /// Turns the reminder on. The page explains the iPhone's question first, if it was never asked.
    func turnReminderOn(night: Bool = false) {
        app.switches.matching(NSPredicate(format: "label CONTAINS %@", night ? "again at night" : "Remind me daily")).firstMatch.switches.firstMatch.tap()
        let go = app.buttons["Continue"]
        if go.waitForExistence(timeout: 6) { shot("16-reminder-explained"); go.tap() }
    }

    /// The test store of iOS 18.6 needed 17 seconds and more for a purchase on a slow Mac (seen Dec 27, 2026).
    var payingTakes: TimeInterval { 60 }

    /// The plan ends at once, as after a refund.
    func endPlan() throws {
        try session.refundTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        Thread.sleep(forTimeInterval: 1)
    }

    func answerPermission(_ answer: String) -> Bool {
        let b = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons[answer]
        guard b.waitForExistence(timeout: 40) else { return false }
        shot("16-permission"); b.tap()
        return true
    }
}

/// Walks the app in the order of the approved workflow and keeps a picture of every screen.
final class WalkTests: AppCase {
    func testFirstDayAndFreeUse() {
        start("-reset")
        shot("01-welcome")
        tap("World English Bible"); tap("King James"); tap("Continue"); shot("02-steps")
        back(); XCTAssertTrue(button("Continue").waitForExistence(timeout: 8), "Back leads to the welcome"); tap("Continue")
        tap("I’ve added it"); shot("07-today")
        let words = { self.app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'good tidings'")).firstMatch }
        XCTAssertTrue(words().waitForExistence(timeout: 5)); tap("Today’s English"); shot("07b-today-english")
        XCTAssertTrue(button("King James").waitForExistence(timeout: 5)); XCTAssertFalse(words().exists, "Other words, same verse")
        tap("King James"); XCTAssertTrue(words().waitForExistence(timeout: 5))
        tap("Share"); shot("08-share"); tap("Copy the words"); tap("Close")
        tap("Settings"); shot("10-settings")
        tap("Add to Home Screen"); shot("10b-home-steps"); back()
        tap("Privacy policy"); shot("10c-privacy"); back(); back()
        tap("Styles"); shot("15a-styles-free"); tap("Coral"); shot("15b-locked-style"); tap("Close"); back()
        tap("Reminder"); shot("16a-reminder-free"); back()
        XCTAssertTrue(app.staticTexts["Luke 2:10"].exists || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Luke 2:10'")).firstMatch.exists)
    }

    func testBuyingPlus() throws {
        start("-reset", "-skipWelcome")
        tap("Topics"); shot("11-topics-free")
        tap("Peace"); XCTAssertTrue(app.buttons["Get it with Plus"].waitForExistence(timeout: 8)); shot("11b-preview-topic"); toPrices(); shot("12-plus")
        XCTAssertTrue(app.buttons["Restore"].isHittable, "Terms and restore show without scrolling")
        tap("$19.99"); shot("12b-plus-yearly"); tap("$4.99")
        button("Subscribe for").doubleTap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: payingTakes), "Back on Topics after paying")
        XCTAssertTrue(app.buttons["Peace"].isSelected)
        XCTAssertEqual(session.allTransactions().count, 1, "Two quick taps pay once")
        shot("14-topic-on")
        tap("Done"); shot("14b-today-topic")
        tap("Styles"); tap("Olive"); shot("15-styles"); tap("Done"); shot("15c-today-olive")
        tap("Reminder"); turnReminderOn()
        _ = answerPermission("Allow")
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 8), "The time can be picked"); shot("17-reminder")
        let wheels = app.pickerWheels
        if wheels.firstMatch.exists { wheels.element(boundBy: 0).adjust(toPickerWheelValue: "8"); wheels.element(boundBy: 1).adjust(toPickerWheelValue: "45"); shot("17b-new-time") }
        back(); XCTAssertTrue(button("Reminder").label.contains("8:45"), "The time that was picked: \(button("Reminder").label)")
        tap("Settings"); shot("10d-settings-plus")
        XCTAssertFalse(app.buttons["Get Plus"].exists, "Selling stops after paying")
        start(); XCTAssertTrue(button("Reminder").waitForExistence(timeout: 8))
        XCTAssertTrue(button("Reminder").label.contains("8:45"), "Kept after closing the app: \(button("Reminder").label)")
        checkLook("Olive", "Today with Plus")

        // The plan ends. Everything that was picked and paid for must go, in what the app says and in what it draws.
        // By a refund: on iOS 27.2 the app does not notice a monthly plan that the test store ends by command.
        // The app is closed at that moment, or it would say so at once and not again when it opens.
        app.terminate(); try endPlan()
        start(); XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 15)); tap("OK"); shot("19-plan-ended")
        checkFreeRows(reminder: false); checkLook("Cobalt", "Today after the plan ended")
        XCTAssertTrue(button("Reminder").label.contains("8:45"), "The daily reminder is free and goes on: \(button("Reminder").label)")
    }

    /// The usual way a plan ends: the app waits in the background, the paid month runs out, and the user comes back.
    /// The app is deaf here, so nothing but coming back can tell it.
    func testPlusRunsOutInTheBackground() throws {
        session.timeRate = .oneRenewalEveryThirtySeconds
        defer { session.timeRate = .realTime }
        start("-reset", "-skipWelcome", "-deaf"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 8))
        let daily = verseOnToday
        tap("Topics"); tap("Peace"); tap("Subscribe for")
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: payingTakes)); tap("Done")
        tap("Styles"); tap("Olive"); tap("Done")
        tap("Reminder"); turnReminderOn(); _ = answerPermission("Allow")
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 8)); back()
        for (row, value) in [("Topics", "Peace"), ("Styles", "Olive"), ("Reminder", "7:00")] {
            XCTAssertTrue(button(row).waitForExistence(timeout: 8)); XCTAssertTrue(button(row).label.contains(value), button(row).label)
        }
        XCTAssertNotEqual(verseOnToday, daily); checkLook("Olive", "Today with Plus")

        leave()
        let end = { self.session.allTransactions().compactMap(\.expirationDate).max() ?? .distantPast }
        let last = try XCTUnwrap(session.allTransactions().max { $0.purchaseDate < $1.purchaseDate })
        try session.disableAutoRenewForTransaction(identifier: last.identifier)
        for _ in 0..<90 where end() > .now.addingTimeInterval(-2) { Thread.sleep(forTimeInterval: 1) }
        XCTAssertLessThan(end(), .now, "The month is over")
        app.activate()
        XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10)); shot("26-back-after-the-end"); tap("OK")
        checkFreeRows(reminder: false); XCTAssertEqual(verseOnToday, daily); checkLook("Cobalt", "Today after coming back")
        XCTAssertTrue(button("Reminder").label.contains("7:00"), button("Reminder").label)
        leave(); Thread.sleep(forTimeInterval: 2); app.activate()
        XCTAssertFalse(app.staticTexts["Plus has ended"].waitForExistence(timeout: 5), "Says so only once")
    }

    /// Apple's page must come, or the second press opens its address. One of the two has to work on every phone.
    func testManagingThePlanLeadsSomewhere() {
        start("-reset", "-skipWelcome"); tap("Topics"); tap("Peace"); tap("Subscribe for")
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: payingTakes)); tap("Done")
        tap("Settings"); XCTAssertTrue(button("Manage subscription").waitForExistence(timeout: 8)); Thread.sleep(forTimeInterval: 1)
        // The page's own colors at a few places. Apple's page covers or darkens them. On an iPhone it is nearly as light as ours, but the strip above it gets dark.
        func look() -> [Int] { [0.008, 0.2, 0.5, 0.8].flatMap { y in [0.015, 0.5].map { x in let c = color(x: x, y: y); return Int(c.red) + Int(c.green) + Int(c.blue) } } }
        let before = look()
        func changed() -> Bool { zip(before, look()).contains { abs($0 - $1) > 30 } }
        tap("Manage subscription")
        for _ in 0..<15 where !changed() { Thread.sleep(forTimeInterval: 1) }
        shot("10e-manage")
        if changed() { return }
        print("AUDIT| Apple's page did not come, pressed again")
        tap("Manage subscription")
        for _ in 0..<20 where app.state == .runningForeground { Thread.sleep(forTimeInterval: 1) }
        shot("10f-manage-address"); XCTAssertNotEqual(app.state, .runningForeground, "Nothing opened")
    }

    /// Leaving the app ends the visit of the first day, so the Plus page may come the next time, without a new start.
    func testPlusPageOpensWhenComingBack() {
        start("-reset", "-newUser", "-hasWidget"); tap("Continue"); tap("I’ve added it")
        XCTAssertFalse(button("Subscribe for").waitForExistence(timeout: 7), "Not right after the welcome")
        leave(); Thread.sleep(forTimeInterval: 2); app.activate()
        XCTAssertTrue(button("Subscribe for").waitForExistence(timeout: 12))
    }

    /// Plus ends while a picture is ready to be sent. The page and its button must change to the free picture by themselves.
    func testPlusEndsWhileAPictureIsReady() throws {
        for place in ["Share", "Favorites"] {
            session.clearTransactions()
            start("-reset", "-skipWelcome", "-topic", "Peace", "-style", "Rose")
            tap("Styles"); tap("Rose"); tap("Subscribe for")
            XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: payingTakes)); tap("Done")
            if place == "Favorites" { tap("Save to favorites"); tap("Favorites"); tap("Share ") } else { tap("Share") }
            XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); checkLook("Rose", "\(place) with Plus", page: false)
            try endPlan()
            Thread.sleep(forTimeInterval: 8)
            checkLook("Cobalt", "\(place) after Plus ended", page: false); shot("25-ended-while-open-\(place)")
            XCTAssertTrue(button("Share picture").waitForExistence(timeout: 5), "A new picture is ready")
            tap("Close")
            XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10), "Says so once the page is closed")
            tap("OK")
        }
    }

    func testFavorites() {
        start("-reset", "-skipWelcome")
        XCTAssertFalse(button("Favorites").exists, "Nothing saved yet")
        tap("Save to favorites"); XCTAssertTrue(button("Favorites").waitForExistence(timeout: 5)); shot("18-today-favorite")
        start(); tap("Favorites"); shot("18b-favorites")
        tap("Share Luke 2:10"); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); tap("Close")
        XCTAssertTrue(button("Send all as text").exists)
        tap("Remove from favorites"); XCTAssertTrue(button("Save to favorites").waitForExistence(timeout: 5), "Can be saved again at once")
        XCTAssertFalse(button("Send all as text").exists)
        back(); XCTAssertTrue(button("Topics").waitForExistence(timeout: 5)); XCTAssertFalse(button("Favorites").exists)
    }

    /// The Plus page opens by itself once ever, never on the first day and never without a widget.
    func testPlusPageOpensByItselfOnce() {
        let page = button("Subscribe for")
        start("-reset", "-newUser", "-hasWidget")
        tap("Continue"); tap("I’ve added it")
        XCTAssertFalse(page.waitForExistence(timeout: 7), "Not right after the welcome")
        start(); XCTAssertFalse(page.waitForExistence(timeout: 7), "Not without a widget")
        start("-hasWidget"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 5), "The verse comes first")
        XCTAssertTrue(page.waitForExistence(timeout: 12)); shot("24-plus-by-itself")
        tap("Close"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 5), "Back on the verse")
        start("-hasWidget"); XCTAssertFalse(page.waitForExistence(timeout: 7), "Only once")
    }

    /// iOS 27 still lists a purchase that a parent refused. It must not open Plus.
    func testRefusedByAParentStaysFree() throws {
        session.askToBuyEnabled = true
        defer { session.askToBuyEnabled = false }
        start("-reset", "-skipWelcome")
        tap("Topics"); tap("Peace"); tap("Subscribe for")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: payingTakes), "Says that a parent has to approve"); shot("23-parent-asked")
        app.alerts.firstMatch.buttons.firstMatch.tap()
        try session.declineAskToBuyTransaction(identifier: XCTUnwrap(session.allTransactions().first).identifier)
        Thread.sleep(forTimeInterval: 2)
        start(); tap("Settings")
        XCTAssertTrue(button("Get Plus").waitForExistence(timeout: 5), "Still free after the refusal"); shot("23b-still-free")
    }

    private func checkFreeRows(reminder: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        for (row, value) in [("Topics", "Daily verse"), ("Styles", "Cobalt"), ("Reminder", "Off")] where reminder || row != "Reminder" {
            XCTAssertTrue(button(row).waitForExistence(timeout: 8), row, file: file, line: line)
            XCTAssertTrue(button(row).label.contains(value), "\(row) says \(button(row).label), not \(value)", file: file, line: line)
        }
    }

    /// The colors and the verse in every place that shows them, first with Plus and then after it ended.
    func testNothingPaidIsDrawnAfterPlusEnds() {
        func checkPlaces(_ style: String, _ when: String) {
            checkLook(style, "Today \(when)")
            tap("Share"); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); checkLook(style, "Share \(when)", page: false); shot("22-share-\(when)"); tap("Close")
            tap("Favorites"); tap("Share "); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10))
            checkLook(style, "Saved verse \(when)", page: false); shot("22b-saved-\(when)"); tap("Close"); back()
        }
        start("-reset", "-skipWelcome"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 8))
        let daily = verseOnToday
        start("-reset", "-skipWelcome", "-plus", "yearly", "-topic", "Peace", "-style", "Rose"); tap("Save to favorites")
        XCTAssertTrue(button("Topics").label.contains("Peace")); XCTAssertTrue(button("Styles").label.contains("Rose"))
        XCTAssertNotEqual(verseOnToday, daily); checkPlaces("Rose", "with Plus")

        start("-wasPlus", "yearly"); XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10)); tap("OK")
        checkFreeRows(); XCTAssertEqual(verseOnToday, daily, "The free daily verse"); checkPlaces("Cobalt", "after Plus")
        tap("Topics"); XCTAssertTrue(button("New verse").label.contains("Once a day"), button("New verse").label); back()
        tap("Settings"); XCTAssertTrue(button("Get Plus").waitForExistence(timeout: 5)); XCTAssertFalse(button("Manage").exists)
    }

    /// The locks and the words about the plan, on every page that has them. Nobody picks anything here, so a mix-up can't be wiped away.
    func testLocksForEachPerson() {
        continueAfterFailure = false
        let paid = ["-topic", "Peace", "-style", "Rose"]
        for (who, plan, args) in [("never paid", "", []), ("monthly", "Monthly plan", ["-plus", "monthly"] + paid), ("yearly", "Yearly plan", ["-plus", "yearly"] + paid),
                                  ("yearly, nothing picked", "Yearly plan", ["-plus", "yearly"]), ("ended", "", ["-wasPlus", "yearly"] + paid)] {
            let has = !plan.isEmpty, picked = has && args.contains("Peace")
            app.terminate()
            app.launchArguments = ["-reset", "-skipWelcome", "-date", "2026-12-24 09:41"] + args
            app.launch()
            if who == "ended" { XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10)); tap("OK") }
            func check(_ what: String, _ found: Bool, _ expected: Bool, line: UInt = #line) { XCTAssertEqual(found, expected, "\(who): \(what)", line: line) }
            func isLocked(_ name: String) -> Bool { (button(name).value as? String)?.contains("Part of Plus") == true }
            XCTAssertTrue(button("Reminder").waitForExistence(timeout: 8))
            check("lock on Reminder", button("Reminder").label.contains("Part of Plus"), false)

            tap("Topics"); XCTAssertTrue(button("Peace").waitForExistence(timeout: 8))
            for topic in ["Peace", "Hope", "Follow your day"] { check("lock on \(topic)", isLocked(topic), !has) }
            check("Peace picked", button("Peace").isSelected, picked); check("Daily verse picked", button("Daily verse").isSelected, !picked); check("lock on Daily verse", isLocked("Daily verse"), false)
            let often = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Every 3 hours")).firstMatch
            check("New verse every 3 hours", often.exists, picked)
            check("See Plus", button("See Plus").exists, !has); check("Done", app.buttons["Done"].exists, has)
            if who == "yearly" {
                tap("New verse"); tap("Once a day"); XCTAssertTrue(often.waitForNonExistence(timeout: 5), "Once a day is shown")
            }
            back()

            tap("Styles"); XCTAssertTrue(button("Rose").waitForExistence(timeout: 8))
            for style in ["Coral", "Olive", "Night", "Rose", "Gold", "Your own photo"] { check("lock on \(style)", isLocked(style), !has) }
            check("lock on Cobalt", isLocked("Cobalt"), false); check("Rose picked", button("Rose").isSelected, picked); check("Cobalt picked", button("Cobalt").isSelected, !picked); back()

            tap("Reminder"); XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 8))
            check("lock on the daily reminder", app.switches.firstMatch.label.contains("Part of Plus"), false)
            let night = app.switches.matching(NSPredicate(format: "label CONTAINS %@", "again at night")).firstMatch
            check("lock on the night reminder", night.label.contains("Part of Plus"), !has); back()

            tap("Settings"); XCTAssertTrue(button("Restore purchase").waitForExistence(timeout: 8))
            check("Get Plus", button("Get Plus").exists, !has); check("Manage subscription", button("Manage subscription").exists, has)
            for name in ["Monthly plan", "Yearly plan"] {
                check(name, app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch.exists, plan == name)
            }
        }
    }

    /// Someone who never paid.
    func testFreeStaysFree() {
        start("-reset", "-skipWelcome")
        checkFree()
    }

    /// Someone whose Plus ended, with everything they had picked still saved.
    func testFreeStaysFreeAfterPlusEnded() {
        start("-reset", "-skipWelcome", "-wasPlus", "yearly", "-topic", "Peace", "-style", "Rose")
        XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10)); tap("OK")
        checkFree()
    }

    /// Presses every free thing. None may open the price page, and every choice must be kept.
    private func checkFree() {
        continueAfterFailure = false
        // Only the price page has a button with exactly this name.
        func free(_ what: String, line: UInt = #line) {
            XCTAssertFalse(app.buttons["Restore"].waitForExistence(timeout: 1.5) || app.buttons["Get it with Plus"].exists, "\(what) opened the price page", line: line)
        }
        func sends(_ name: String, line: UInt = #line) {
            XCTAssertTrue(button(name).waitForExistence(timeout: 10), "\(name) is missing", line: line)
            tap(name, line: line); Thread.sleep(forTimeInterval: 3); free(name, line: line)
            XCTAssertFalse(button(name).isHittable, "\(name) did not open the iPhone's list of apps", line: line)
        }
        XCTAssertTrue(button("Topics").waitForExistence(timeout: 8))
        tap("Styles"); tap("Cobalt"); free("Cobalt"); XCTAssertTrue(button("Cobalt").isSelected); tap("Done")
        tap("Topics"); tap("Daily verse"); free("Daily verse"); XCTAssertTrue(button("Daily verse").isSelected); back()

        let classic = verseOnToday
        for _ in 0..<3 {
            tap("Today’s English"); free("Today's English"); XCTAssertTrue(button("King James").waitForExistence(timeout: 5))
            XCTAssertNotEqual(verseOnToday, classic)
            tap("King James"); free("King James"); XCTAssertTrue(button("Today’s English").waitForExistence(timeout: 5)); XCTAssertEqual(verseOnToday, classic)
        }

        tap("Share"); free("Share"); tap("Copy the words"); free("Copy the words")
        XCTAssertTrue(button("Copied").waitForExistence(timeout: 5)); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); tap("Close")

        tap("Settings"); free("Settings")
        for steps in ["Add to Lock Screen", "Add to Home Screen"] { tap(steps); free(steps); XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '3. '")).firstMatch.waitForExistence(timeout: 5), "\(steps) shows its steps"); back() }
        tap("Bible"); tap("World English Bible"); free("World English Bible")
        XCTAssertTrue(button("Bible").label.contains("Today’s English"), button("Bible").label); back()
        let modern = verseOnToday; XCTAssertNotEqual(modern, classic, "The other Bible has other words")

        // Three days, a favorite on each. The app is closed in between.
        for day in 24...26 {
            start(date: "2026-12-\(day) 09:41")
            tap("Save to favorites"); free("The heart, December \(day)"); XCTAssertTrue(button("Remove from favorites").waitForExistence(timeout: 5))
        }
        start(); XCTAssertTrue(button("Favorites").waitForExistence(timeout: 8)); XCTAssertEqual(verseOnToday, modern, "The Bible is kept")
        checkFreeRows(reminder: false); XCTAssertTrue(button("Favorites").label.contains("3"), button("Favorites").label)
        tap("Favorites"); free("Favorites")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", String(modern.prefix(30)))).firstMatch.waitForExistence(timeout: 5), "Favorites are in the chosen Bible")
        tap("Share Luke 2:10"); free("Sharing a favorite"); sends("Share picture")
        start(); tap("Favorites"); sends("Send all as text")
        start(); tap("Share"); sends("Share picture")
        start(); tap("Settings"); tap("Bible"); tap("King James"); free("King James"); back(); XCTAssertEqual(verseOnToday, classic)

        // With Plus the app shows what is saved, so this proves that the free choices were kept and not only drawn.
        start("-plus", "yearly"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 8)); checkFreeRows(reminder: false)
        XCTAssertEqual(verseOnToday, classic)
    }

    func testPlusEnded() {
        start("-reset", "-skipWelcome", "-wasPlus", "yearly", "-topic", "Peace", "-style", "Rose")
        XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10))
        shot("21-ended"); tap("OK"); shot("21b-free-again")
        checkFreeRows()
        let plus = button("Subscribe for")
        tap("Topics"); XCTAssertTrue(button("Daily verse").isSelected); XCTAssertFalse(button("Peace").isSelected)
        for name in ["Peace", "New verse"] { tap(name); toPrices(); XCTAssertTrue(plus.waitForExistence(timeout: 10), name); tap("Close") }
        back(); tap("Styles"); XCTAssertTrue(button("Cobalt").isSelected); XCTAssertFalse(button("Rose").isSelected)
        tap("Rose"); toPrices(); XCTAssertTrue(plus.waitForExistence(timeout: 10), "Rose"); tap("Close")
        back(); tap("Reminder"); turnReminderOn(night: true); XCTAssertTrue(plus.waitForExistence(timeout: 10), "Second reminder"); tap("Close")
    }

    /// The new pages, as someone free sees and uses them.
    func testReadingSearchingAndWallpaper() {
        start("-reset", "-skipWelcome")
        tap("Read the Bible"); XCTAssertTrue(button("Genesis").waitForExistence(timeout: 8)); shot("80-books")
        tap("Psalms"); shot("81-chapters"); tap("Chapter 23")
        func words(_ text: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }
        XCTAssertTrue(words("green pastures").waitForExistence(timeout: 8)); shot("82-psalm-23")
        XCTAssertTrue(words("leadeth").exists); tap("Today’s English"); XCTAssertTrue(words("leads").waitForExistence(timeout: 5)); shot("82b-psalm-23-web")
        tap("Next chapter"); XCTAssertTrue(app.navigationBars["Psalm 24"].waitForExistence(timeout: 5)); back(); back()
        let field = app.textFields.firstMatch
        field.tap(); field.typeText("still waters")
        XCTAssertTrue(words("Psalm 23:2").waitForExistence(timeout: 15)); shot("83-search")
        // The Bible has a comma in the middle of these words.
        tap("Clear"); field.tap(); field.typeText("be still and know"); XCTAssertTrue(words("Psalm 46:10").waitForExistence(timeout: 15)); shot("83b-search-comma")
        tap("Clear"); field.tap(); field.typeText("John 3:16"); XCTAssertTrue(button("John 3:16").waitForExistence(timeout: 8)); tap("John 3:16")
        XCTAssertTrue(words("only begotten Son").waitForExistence(timeout: 8)); Thread.sleep(forTimeInterval: 1); shot("84-john-3-16")
        XCTAssertTrue(words("only begotten Son").isHittable, "The verse is on the screen")
        start(); XCTAssertTrue(button("Read the Bible").waitForExistence(timeout: 8)); XCTAssertTrue(button("Read the Bible").label.contains("John 3"), button("Read the Bible").label)

        tap("More for this verse"); shot("85-more"); tap("Read the whole chapter"); XCTAssertTrue(app.navigationBars["Luke 2"].waitForExistence(timeout: 8)); shot("85b-luke-2"); back()
        // Twice, and the app must still answer after each: in another app the iPhone's voice made everything stand still.
        // The longest verse, because a slow Mac needs longer to find the button than a short one takes to read.
        start(date: "2028-06-17 09:41")
        for _ in 0..<2 {
            tap("More for this verse"); tap("Read aloud"); tap("More for this verse")
            let stop = button("Stop reading"); XCTAssertTrue(stop.waitForExistence(timeout: 12), "Nothing is read")
            if let place = try? stop.snapshot().frame { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.midX, dy: place.midY)).tap() }
        }
        tap("Topics"); XCTAssertTrue(button("Peace").waitForExistence(timeout: 8)); back(); start()
        tap("More for this verse"); tap("Make a wallpaper"); XCTAssertTrue(button("Save wallpaper").waitForExistence(timeout: 15)); shot("86-wallpaper"); tap("Save wallpaper")
        Thread.sleep(forTimeInterval: 3); XCTAssertFalse(button("Save wallpaper").isHittable, "The iPhone's list of apps did not open"); shot("86b-save")
        XCTAssertFalse(app.buttons["Restore"].exists, "All of this is free")
        // The last step, because closing the menu again by a tap beside it did not always work.
        start()
        // Read to the end, the button changes back by itself.
        tap("More for this verse"); tap("Read aloud"); Thread.sleep(forTimeInterval: 30)
        tap("More for this verse")
        // A Mac without sound may never finish, so this only reports.
        print("AUDIT| the reading ended by itself: \(button("Read aloud").waitForExistence(timeout: 8))")
    }

    /// The free reminder, from someone who never paid.
    func testTheDailyReminderIsFree() {
        start("-reset", "-skipWelcome"); tap("Reminder"); turnReminderOn(); _ = answerPermission("Allow")
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 8)); shot("87-free-reminder"); XCTAssertFalse(app.buttons["Restore"].exists)
        back(); XCTAssertTrue(button("Reminder").label.contains("7:00"), button("Reminder").label)
    }

    /// Each paid thing on the user's own verse, then the price.
    func testPreviews() {
        start("-reset", "-skipWelcome")
        let try_ = app.buttons["Get it with Plus"]
        func preview(_ name: String) { XCTAssertTrue(try_.waitForExistence(timeout: 10), name); shot("88-preview-\(name)"); XCTAssertFalse(app.buttons["Restore"].exists); tap("Close"); XCTAssertTrue(try_.waitForNonExistence(timeout: 8)) }
        tap("More for this verse"); tap("Keep on the widget"); preview("keep")
        tap("More for this verse"); tap("Learn by heart"); preview("learn")
        tap("Topics"); tap("Follow your day"); preview("day"); tap("Grief"); preview("topic"); back()
        tap("Styles"); tap("Rose"); preview("style"); back()
        tap("Settings"); tap("App icon"); shot("89-icons-free"); tap("Gold"); preview("icon"); back(); back()
        tap("Topics"); tap("Follow your day"); tap("Subscribe for")
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: payingTakes)); XCTAssertTrue(app.buttons["Follow your day"].isSelected); shot("90-day-on")
        tap("Choose the topics"); shot("91-day"); tap("Morning"); tap("Love"); XCTAssertTrue(button("Morning").label.contains("Love") || app.staticTexts["Love"].waitForExistence(timeout: 5)); shot("91b-day-love")
    }

    func testWithPlusTheNewThingsWork() {
        for (hour, style) in [("08", "Gold"), ("13", "Olive"), ("18", "Coral"), ("23", "Night")] {
            app.terminate(); app.launchArguments = ["-reset", "-skipWelcome", "-plus", "yearly", "-followsDay", "-date", "2026-12-24 \(hour):10"]; app.launch()
            XCTAssertTrue(button("Topics").waitForExistence(timeout: 8)); checkLook(style, "Today at \(hour)"); shot("92-day-\(hour)")
            XCTAssertTrue(button("Topics").label.contains("Your day"), button("Topics").label)
        }
        start("-reset", "-skipWelcome", "-plus", "yearly", "-kept", "PSA_23:1", "-learningDays", "4")
        XCTAssertTrue(button("Show the words").waitForExistence(timeout: 8)); shot("93-learning"); XCTAssertTrue(verseOnToday.contains("blank"), verseOnToday)
        tap("Show the words"); XCTAssertTrue(button("Hide the words").waitForExistence(timeout: 5)); XCTAssertTrue(verseOnToday.contains("shepherd"), verseOnToday)
        tap("Topics"); shot("93b-topics-learning"); tap("By heart"); XCTAssertTrue(button("Daily verse").isSelected); back()
        start("-reset", "-skipWelcome", "-plus", "yearly", "-ownPhoto", "-style", "Rose"); XCTAssertTrue(button("Styles").waitForExistence(timeout: 8)); shot("94-photo")
        XCTAssertTrue(button("Styles").label.contains("Your photo")); tap("Styles"); shot("94b-photo-styles"); tap("Remove the photo"); back(); checkLook("Rose", "Today without the photo")
        tap("Settings"); tap("App icon"); tap("Rose"); Thread.sleep(forTimeInterval: 3); shot("95-icon-changed")
        let ok = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["OK"]; if ok.waitForExistence(timeout: 5) { ok.tap() }
        XCTAssertTrue(button("Rose").isSelected); tap("Cobalt"); if ok.waitForExistence(timeout: 5) { ok.tap() }
        back(); back(); tap("Reminder"); turnReminderOn(night: true); shot("96-night-reminder")
    }

    /// On every page with buttons that stay in place, at the usual and at the largest letters.
    func testLastWordsStandAboveTheButtons() {
        for size in ["L", "AccessibilityXXXL"] {
            app.terminate()
            app.launchArguments = ["-reset", "-date", "2026-12-24 09:41", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory" + size]
            app.launch()
            tap("Continue"); checkEnd("Tap the wide one", above: "I’ve added it", size: size); tap("Skip for now")
            tap("Topics"); checkEnd("Your widgets show verses", above: "See Plus", size: size); back()
            tap("Styles"); checkEnd("Colors the app", above: "Done", size: size); back()
            tap("Share"); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); checkEnd("Sends this picture", above: "Share picture", size: size); tap("Close")
            tap("Save to favorites"); tap("Favorites"); checkEnd("Saved on this iPhone only", above: "Send all as text", size: size)
        }
    }

    func testStylesLongVerseAndLargeText() {
        start("-reset", "-skipWelcome", "-plus", "yearly", "-style", "Night", "-topic", "Grief"); shot("30-night")
        start("-reset", "-skipWelcome", "-plus", "yearly", "-style", "Gold", "-topic", "Hope", "-bible", "web"); shot("31-gold")
        app.terminate()
        app.launchArguments = ["-reset", "-skipWelcome", "-date", "2026-12-24 09:41", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch(); shot("32-large-text-today")
        tap("Topics"); shot("33-large-text-topics")
        app.swipeUp(); app.swipeUp()
        XCTAssertLessThan(button("Forgiveness").frame.maxY, button("See Plus").frame.minY, "The last topic scrolls clear of the button")
        shot("33b-large-text-topics-end")
        app.swipeDown(); app.swipeDown(); tap("Peace"); shot("34a-large-text-preview"); toPrices(); shot("34-large-text-plus")
    }
}
