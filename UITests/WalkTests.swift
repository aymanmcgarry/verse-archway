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

    // MARK: Other languages. Tools/switch_on.py adds texts.json; without it everything below stays English.

    static let texts: [String: String] = Bundle(for: AppCase.self).url(forResource: "texts", withExtension: "json")
        .flatMap { try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: $0)) } ?? [:]
    static var isTranslated: Bool { !texts.isEmpty }

    /// The words on the screen for an English text. "Subscribe for" also finds "Subscribe for %@ a month", up to the blank.
    func t(_ english: String) -> String {
        if let own = Self.texts[english] { return own }
        guard let long = Self.texts.first(where: { $0.key.hasPrefix(english + " %@") })?.value, let blank = long.range(of: "%@") else { return english }
        return String(long[..<blank.lowerBound]).trimmingCharacters(in: CharacterSet(charactersIn: "\u{2068} "))
    }

    /// Names that stay in Latin letters.
    private static let names = ["Verse Archway", "World English Bible", "Plus", "Apple", "iPhone", "US$", "USD"]
    /// Set while an English verse is on the screen on purpose.
    var showsEnglishVerse = false

    /// Fails on a text left in English and on words outside the screen.
    private func checkTranslation(_ screen: String) {
        guard Self.isTranslated, app.state == .runningForeground, let all = try? app.snapshot() else { return }
        let window = all.frame
        func look(_ e: XCUIElementSnapshot) {
            if [.staticText, .button, .switch].contains(e.elementType), !e.label.isEmpty {
                var words = e.label
                for name in Self.names { words = words.replacingOccurrences(of: name, with: "") }
                let isEnglish = words.range(of: "[A-Za-z]{2,}", options: .regularExpression) != nil
                if isEnglish, !(showsEnglishVerse && words.count > 40) { XCTFail("\(screen): still in English: \(e.label)") }
                if e.elementType == .staticText, e.frame.width > 0, e.frame.minX < window.minX - 1 || e.frame.maxX > window.maxX + 1 {
                    XCTFail("\(screen): outside the screen: \(e.label) \(e.frame)")
                }
            }
            e.children.forEach(look)
        }
        look(all)
    }

    func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.7)
        checkTranslation(name)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }

    func button(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", t(name))).firstMatch
    }

    func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = button(name)
        XCTAssertTrue(b.waitForExistence(timeout: 8), "No button: \(name)", file: file, line: line)
        guard b.exists else { return }
        // A tile below the screen can count as hittable in an Arabic app.
        for _ in 0..<4 where !b.isHittable || b.frame.midY > app.frame.maxY - 10 { app.swipeUp() }
        b.tap()
    }

    /// The card with the price for "a month" or "a year".
    func price(_ time: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label ENDSWITH %@ AND NOT label BEGINSWITH %@", t(time), t("Subscribe for"))).firstMatch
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
        app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(?s).*[0-9٠-٩]+:[0-9٠-٩]+.*")).firstMatch.label
    }

    /// Scrolls to the end of a page. Its last words must stand above the buttons that stay in place.
    func checkEnd(_ words: String, above name: String, size: String = "", file: StaticString = #filePath, line: UInt = #line) {
        let whole = Self.texts.first { $0.key.hasPrefix(words) }?.value ?? words
        let last = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", whole)).firstMatch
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

    /// Arabic digits as 0 to 9.
    func latin(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { (0x660...0x669).contains($0.value) ? Unicode.Scalar($0.value - 0x660 + 48)! : $0 }))
    }

    /// Turns the wheels from the first time, 7:00. They are found by what they show, because their order differs by language.
    func pick(hour: Int, minute: Int, file: StaticString = #filePath, line: UInt = #line) {
        let wheels = app.pickerWheels.allElementsBoundByIndex
        func shows(_ wheel: XCUIElement, _ start: String) -> Bool { latin(wheel.value as? String ?? "").drop { !$0.isNumber }.hasPrefix(start) }
        guard let hours = wheels.first(where: { shows($0, "7") }), let minutes = wheels.first(where: { shows($0, "00") }) else {
            return XCTFail("No wheels at 7:00: \(wheels.map { $0.value as? String ?? "?" })", file: file, line: line)
        }
        let arabic = latin(hours.value as? String ?? "") != hours.value as? String
        func digits(_ n: Int) -> String { arabic ? String(String.UnicodeScalarView("\(n)".unicodeScalars.map { Unicode.Scalar($0.value - 48 + 0x660)! })) : "\(n)" }
        minutes.adjust(toPickerWheelValue: digits(minute)); hours.adjust(toPickerWheelValue: digits(hour))
    }

    /// Turns the reminder on. The page explains the iPhone's question first, if it was never asked.
    func turnReminderOn() {
        app.switches.firstMatch.switches.firstMatch.tap()
        let go = app.buttons[t("Continue")]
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
        let b = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons[t(answer)]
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
        tap("I’ve added it"); shot("07-today")
        if Self.isTranslated { XCTAssertGreaterThan(button("Settings").frame.midX, app.frame.midX, "Arabic pages start at the right") }
        let words = { self.app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", self.t("good tidings"))).firstMatch }
        XCTAssertTrue(words().waitForExistence(timeout: 5)); tap("Today’s English"); showsEnglishVerse = true; shot("07b-today-english"); showsEnglishVerse = false
        XCTAssertTrue(button("King James").waitForExistence(timeout: 5)); XCTAssertFalse(words().exists, "Other words, same verse")
        tap("King James"); XCTAssertTrue(words().waitForExistence(timeout: 5))
        tap("Share"); shot("08-share"); tap("Copy the words"); tap("Close")
        tap("Settings"); shot("10-settings")
        tap("Add to Home Screen"); shot("10b-home-steps"); back()
        tap("Privacy policy"); shot("10c-privacy"); back(); back()
        tap("Styles"); shot("15a-styles-free"); tap("Coral"); shot("15b-locked-style"); tap("Close"); back()
        tap("Reminder"); shot("16a-reminder-free"); back()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t("Luke 2:10"))).firstMatch.exists)
    }

    func testBuyingPlus() throws {
        start("-reset", "-skipWelcome")
        tap("Topics"); shot("11-topics-free")
        tap("Peace"); shot("12-plus")
        XCTAssertTrue(app.buttons[t("Restore")].isHittable, "Terms and restore show without scrolling")
        price("a year").tap(); shot("12b-plus-yearly"); price("a month").tap()
        button("Subscribe for").doubleTap()
        XCTAssertTrue(app.buttons[t("Done")].waitForExistence(timeout: payingTakes), "Back on Topics after paying")
        XCTAssertTrue(app.buttons[t("Peace")].isSelected)
        XCTAssertEqual(session.allTransactions().count, 1, "Two quick taps pay once")
        shot("14-topic-on")
        tap("Done"); shot("14b-today-topic")
        tap("Styles"); tap("Olive"); shot("15-styles"); tap("Done"); shot("15c-today-olive")
        tap("Reminder"); turnReminderOn()
        _ = answerPermission("Allow")
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 8), "The time can be picked"); shot("17-reminder")
        pick(hour: 8, minute: 45); shot("17b-new-time")
        back(); XCTAssertTrue(latin(button("Reminder").label).contains("8:45"), "The time that was picked: \(button("Reminder").label)")
        tap("Settings"); shot("10d-settings-plus")
        XCTAssertFalse(app.buttons[t("Get Plus")].exists, "Selling stops after paying")
        start(); XCTAssertTrue(button("Reminder").waitForExistence(timeout: 8))
        XCTAssertTrue(latin(button("Reminder").label).contains("8:45"), "Kept after closing the app: \(button("Reminder").label)")
        checkLook("Olive", "Today with Plus")

        // The plan ends. Everything that was picked and paid for must go, in what the app says and in what it draws.
        // By a refund: on iOS 27.2 the app does not notice a monthly plan that the test store ends by command.
        // The app is closed at that moment, or it would say so at once and not again when it opens.
        app.terminate(); try endPlan()
        start(); XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 15)); tap("OK"); shot("19-plan-ended")
        checkFreeRows(); checkLook("Cobalt", "Today after the plan ended")
        tap("Reminder"); XCTAssertEqual(app.switches.firstMatch.value.map { latin("\($0)") }, "0"); XCTAssertEqual(app.pickerWheels.count, 0)
    }

    /// The usual way a plan ends: the app waits in the background, the paid month runs out, and the user comes back.
    /// The app is deaf here, so nothing but coming back can tell it.
    func testPlusRunsOutInTheBackground() throws {
        session.timeRate = .oneRenewalEveryThirtySeconds
        defer { session.timeRate = .realTime }
        start("-reset", "-skipWelcome", "-deaf"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 8))
        let daily = verseOnToday
        tap("Topics"); tap("Peace"); tap("Subscribe for")
        XCTAssertTrue(app.buttons[t("Done")].waitForExistence(timeout: payingTakes)); tap("Done")
        tap("Styles"); tap("Olive"); tap("Done")
        tap("Reminder"); turnReminderOn(); _ = answerPermission("Allow")
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 8)); back()
        for (row, value) in [("Topics", "Peace"), ("Styles", "Olive"), ("Reminder", "7:00")] {
            XCTAssertTrue(button(row).waitForExistence(timeout: 8)); XCTAssertTrue(latin(button(row).label).contains(t(value)), button(row).label)
        }
        XCTAssertNotEqual(verseOnToday, daily); checkLook("Olive", "Today with Plus")

        XCUIDevice.shared.press(.home)
        let end = { self.session.allTransactions().compactMap(\.expirationDate).max() ?? .distantPast }
        let last = try XCTUnwrap(session.allTransactions().max { $0.purchaseDate < $1.purchaseDate })
        try session.disableAutoRenewForTransaction(identifier: last.identifier)
        for _ in 0..<90 where end() > .now.addingTimeInterval(-2) { Thread.sleep(forTimeInterval: 1) }
        XCTAssertLessThan(end(), .now, "The month is over")
        app.activate()
        XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10)); shot("26-back-after-the-end"); tap("OK")
        checkFreeRows(); XCTAssertEqual(verseOnToday, daily); checkLook("Cobalt", "Today after coming back")
        tap("Reminder"); XCTAssertEqual(app.switches.firstMatch.value.map { latin("\($0)") }, "0"); back()
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 2); app.activate()
        XCTAssertFalse(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 5), "Says so only once")
    }

    /// Leaving the app ends the visit of the first day, so the Plus page may come the next time, without a new start.
    func testPlusPageOpensWhenComingBack() {
        start("-reset", "-newUser", "-hasWidget"); tap("Continue"); tap("I’ve added it")
        XCTAssertFalse(button("Subscribe for").waitForExistence(timeout: 7), "Not right after the welcome")
        XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 2); app.activate()
        XCTAssertTrue(button("Subscribe for").waitForExistence(timeout: 12))
    }

    /// Plus ends while a picture is ready to be sent. The page and its button must change to the free picture by themselves.
    func testPlusEndsWhileAPictureIsReady() throws {
        for place in ["Share", "Favorites"] {
            session.clearTransactions()
            start("-reset", "-skipWelcome", "-topic", "Peace", "-style", "Rose")
            tap("Styles"); tap("Rose"); tap("Subscribe for")
            XCTAssertTrue(app.buttons[t("Done")].waitForExistence(timeout: payingTakes)); tap("Done")
            if place == "Favorites" { tap("Save to favorites"); tap("Favorites"); tap("Share") } else { tap("Share") }
            XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); checkLook("Rose", "\(place) with Plus", page: false)
            try endPlan()
            Thread.sleep(forTimeInterval: 8)
            checkLook("Cobalt", "\(place) after Plus ended", page: false); shot("25-ended-while-open-\(place)")
            XCTAssertTrue(button("Share picture").waitForExistence(timeout: 5), "A new picture is ready")
            tap("Close")
            XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10), "Says so once the page is closed")
            tap("OK")
        }
    }

    func testFavorites() {
        start("-reset", "-skipWelcome")
        XCTAssertFalse(button("Favorites").exists, "Nothing saved yet")
        tap("Save to favorites"); XCTAssertTrue(button("Favorites").waitForExistence(timeout: 5)); shot("18-today-favorite")
        start(); tap("Favorites"); shot("18b-favorites")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", t("Share"), t("Luke 2:10"))).firstMatch.tap(); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); tap("Close")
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
            XCTAssertTrue(button(row).label.contains(t(value)), "\(row) says \(button(row).label), not \(value)", file: file, line: line)
        }
    }

    /// The colors and the verse in every place that shows them, first with Plus and then after it ended.
    func testNothingPaidIsDrawnAfterPlusEnds() {
        func checkPlaces(_ style: String, _ when: String) {
            checkLook(style, "Today \(when)")
            tap("Share"); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); checkLook(style, "Share \(when)", page: false); shot("22-share-\(when)"); tap("Close")
            tap("Favorites"); tap("Share"); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10))
            checkLook(style, "Saved verse \(when)", page: false); shot("22b-saved-\(when)"); tap("Close"); back()
        }
        start("-reset", "-skipWelcome"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 8))
        let daily = verseOnToday
        start("-reset", "-skipWelcome", "-plus", "yearly", "-topic", "Peace", "-style", "Rose"); tap("Save to favorites")
        XCTAssertTrue(button("Topics").label.contains(t("Peace"))); XCTAssertTrue(button("Styles").label.contains(t("Rose")))
        XCTAssertNotEqual(verseOnToday, daily); checkPlaces("Rose", "with Plus")

        start("-wasPlus", "yearly"); XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10)); tap("OK")
        checkFreeRows(); XCTAssertEqual(verseOnToday, daily, "The free daily verse"); checkPlaces("Cobalt", "after Plus")
        tap("Topics"); XCTAssertTrue(button("New verse").label.contains(t("Once a day")), button("New verse").label); back()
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
            if who == "ended" { XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10)); tap("OK") }
            func check(_ what: String, _ found: Bool, _ expected: Bool, line: UInt = #line) { XCTAssertEqual(found, expected, "\(who): \(what)", line: line) }
            func isLocked(_ name: String) -> Bool { (button(name).value as? String)?.contains(t("Part of Plus")) == true }
            XCTAssertTrue(button("Reminder").waitForExistence(timeout: 8))
            check("lock on Reminder", button("Reminder").label.contains(t("Part of Plus")), !has)

            tap("Topics"); XCTAssertTrue(button("Peace").waitForExistence(timeout: 8))
            for topic in ["Peace", "Hope"] { check("lock on \(topic)", isLocked(topic), !has) }
            check("Peace picked", button("Peace").isSelected, picked); check("Daily verse picked", button("Daily verse").isSelected, !picked); check("lock on Daily verse", isLocked("Daily verse"), false)
            let often = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t("Every 3 hours"))).firstMatch
            check("New verse every 3 hours", often.exists, picked)
            check("See Plus", button("See Plus").exists, !has); check("Done", app.buttons[t("Done")].exists, has)
            if who == "yearly" {
                tap("New verse"); tap("Once a day"); XCTAssertTrue(often.waitForNonExistence(timeout: 5), "Once a day is shown")
            }
            back()

            tap("Styles"); XCTAssertTrue(button("Rose").waitForExistence(timeout: 8))
            for style in ["Coral", "Olive", "Night", "Rose", "Gold"] { check("lock on \(style)", isLocked(style), !has) }
            check("lock on Cobalt", isLocked("Cobalt"), false); check("Rose picked", button("Rose").isSelected, picked); check("Cobalt picked", button("Cobalt").isSelected, !picked); back()

            tap("Reminder"); XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 8))
            check("lock on the reminder switch", app.switches.firstMatch.label.contains(t("Part of Plus")), !has); back()

            tap("Settings"); XCTAssertTrue(button("Restore purchase").waitForExistence(timeout: 8))
            check("Get Plus", button("Get Plus").exists, !has); check("Manage subscription", button("Manage subscription").exists, has)
            for name in ["Monthly plan", "Yearly plan"] {
                check(name, app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t(name))).firstMatch.exists, plan == name)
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
        XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10)); tap("OK")
        checkFree()
    }

    /// Presses every free thing. None may open the price page, and every choice must be kept.
    private func checkFree() {
        continueAfterFailure = false
        // Only the price page has a button with exactly this name.
        func free(_ what: String, line: UInt = #line) {
            XCTAssertFalse(app.buttons[t("Restore")].waitForExistence(timeout: 1.5), "\(what) opened the price page", line: line)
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
        for steps in ["Add to Lock Screen", "Add to Home Screen"] { tap(steps); free(steps); XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 5)); back() }
        tap("Bible"); tap("World English Bible"); free("World English Bible")
        XCTAssertTrue(button("Bible").label.contains(t("Today’s English")), button("Bible").label); back()
        let modern = verseOnToday; XCTAssertNotEqual(modern, classic, "The other Bible has other words")

        // Three days, a favorite on each. The app is closed in between.
        for day in 24...26 {
            start(date: "2026-12-\(day) 09:41")
            tap("Save to favorites"); free("The heart, December \(day)"); XCTAssertTrue(button("Remove from favorites").waitForExistence(timeout: 5))
        }
        start(); XCTAssertTrue(button("Favorites").waitForExistence(timeout: 8)); XCTAssertEqual(verseOnToday, modern, "The Bible is kept")
        checkFreeRows(reminder: false); XCTAssertTrue(latin(button("Favorites").label).contains("3"), button("Favorites").label)
        tap("Favorites"); free("Favorites")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", String(modern.prefix(30)))).firstMatch.waitForExistence(timeout: 5), "Favorites are in the chosen Bible")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", t("Share"), t("Luke 2:10"))).firstMatch.tap(); free("Sharing a favorite"); sends("Share picture")
        start(); tap("Favorites"); sends("Send all as text")
        start(); tap("Share"); sends("Share picture")
        start(); tap("Settings"); tap("Bible"); tap("King James"); free("King James"); back(); XCTAssertEqual(verseOnToday, classic)

        // With Plus the app shows what is saved, so this proves that the free choices were kept and not only drawn.
        start("-plus", "yearly"); XCTAssertTrue(button("Topics").waitForExistence(timeout: 8)); checkFreeRows(reminder: false)
        XCTAssertEqual(verseOnToday, classic)
    }

    func testPlusEnded() {
        start("-reset", "-skipWelcome", "-wasPlus", "yearly", "-topic", "Peace", "-style", "Rose")
        XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10))
        shot("21-ended"); tap("OK"); shot("21b-free-again")
        checkFreeRows()
        let plus = button("Subscribe for")
        tap("Topics"); XCTAssertTrue(button("Daily verse").isSelected); XCTAssertFalse(button("Peace").isSelected)
        for name in ["Peace", "New verse"] { tap(name); XCTAssertTrue(plus.waitForExistence(timeout: 10), name); tap("Close") }
        back(); tap("Styles"); XCTAssertTrue(button("Cobalt").isSelected); XCTAssertFalse(button("Rose").isSelected)
        tap("Rose"); XCTAssertTrue(plus.waitForExistence(timeout: 10), "Rose"); tap("Close")
        back(); tap("Reminder"); app.switches.firstMatch.switches.firstMatch.tap(); XCTAssertTrue(plus.waitForExistence(timeout: 10), "Reminder"); tap("Close")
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
        start("-reset", "-skipWelcome", "-plus", "yearly", "-style", "Gold", "-topic", "Hope", "-bible", "web"); showsEnglishVerse = true; shot("31-gold"); showsEnglishVerse = false
        app.terminate()
        app.launchArguments = ["-reset", "-skipWelcome", "-date", "2026-12-24 09:41", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch(); shot("32-large-text-today")
        tap("Topics"); shot("33-large-text-topics")
        app.swipeUp(); app.swipeUp()
        XCTAssertLessThan(button("Forgiveness").frame.maxY, button("See Plus").frame.minY, "The last topic scrolls clear of the button")
        shot("33b-large-text-topics-end")
        app.swipeDown(); app.swipeDown(); tap("Peace"); shot("34-large-text-plus")
    }
}
