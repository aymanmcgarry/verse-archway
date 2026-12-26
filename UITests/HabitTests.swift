import StoreKitTest
import XCTest

/// Closing halfway, other countries, very large text, a refused permission and nothing to restore.
final class HabitTests: AppCase {
    func testChoicesSurviveClosingTheApp() {
        start("-reset")
        tap("World English Bible")
        start()
        XCTAssertTrue(button("World English Bible").waitForExistence(timeout: 8))
        XCTAssertTrue(button("World English Bible").isSelected, "Not asked again")
        tap("Continue"); tap("Skip for now")
        XCTAssertTrue(button("Topics").waitForExistence(timeout: 8))
        start()
        XCTAssertTrue(button("Topics").waitForExistence(timeout: 8), "The welcome shows once")
        start("-plus", "yearly"); tap("Styles"); tap("Rose"); tap("Done")
        start("-plus", "yearly")
        XCTAssertTrue(app.staticTexts["Rose"].waitForExistence(timeout: 8) || button("Styles").label.contains("Rose"))
    }

    func testGermanClockAndPrices() {
        start("-reset", "-skipWelcome", "-AppleLocale", "de_DE")
        tap("Topics"); tap("Peace")
        XCTAssertTrue(button("Subscribe for").waitForExistence(timeout: 10)); shot("40-german-plus")
        start("-reset", "-skipWelcome", "-plus", "yearly", "-AppleLocale", "de_DE")
        tap("Reminder"); turnReminderOn(); _ = answerPermission("Allow")
        shot("41-german-reminder")
        XCTAssertEqual(app.pickerWheels.count, 2, "Hours and minutes, no AM or PM")
    }

    func testLargestTextOnEveryScreen() {
        let huge = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        func open(_ args: [String]) { app.terminate(); app.launchArguments = args + huge + ["-date", "2028-06-17 09:41"]; app.launch() }
        open(["-reset"]); shot("50-huge-welcome"); tap("Continue"); shot("51-huge-steps"); tap("Skip for now"); shot("52-huge-today")
        tap("Share"); shot("53-huge-share"); tap("Close")
        tap("Settings"); shot("54-huge-settings"); back()
        tap("Styles"); shot("55-huge-styles"); back()
        tap("Reminder"); shot("56-huge-reminder"); back()
        tap("Topics"); shot("57-huge-topics"); tap("Forgiveness"); shot("58-huge-plus")
        app.swipeUp(); shot("59-huge-plus-end")
<<<<<<< HEAD
        XCTAssertTrue(button("Subscribe for").isHittable || button("Restore").isHittable, "The end of the page can be reached")
        app.swipeDown(); tap("Close")
        open(["-reset", "-skipWelcome", "-wasPlus", "yearly"]); XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10)); shot("59b-huge-ended")
=======
        for _ in 0..<4 where !button("Restore").isHittable { app.swipeUp() }
        XCTAssertTrue(button("Restore").isHittable, "The end of the page can be reached"); shot("59a-huge-plus-links")
        for _ in 0..<5 where !button("Close").isHittable { app.swipeDown() }
        tap("Close")
        open(["-reset", "-skipWelcome", "-wasPlus", "yearly"]); XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10)); shot("59b-huge-ended")
>>>>>>> main
        app.swipeUp(); XCTAssertTrue(button("Get Plus again").isHittable); shot("59c-huge-ended-end")
    }

    func testLongestVerse() {
        start("-reset", "-skipWelcome", date: "2028-06-17 09:41"); shot("60-longest-verse")
        XCTAssertTrue(button("Reminder").isHittable)
        tap("Share"); shot("61-longest-share")
    }

    /// The iPhone shows every translatable text twice. Text that stays single could not be translated,
    /// and text that is cut off would not fit a longer language.
    func testEveryTextCanBeTranslated() {
        start("-reset", "-skipWelcome", "-NSDoubleLocalizedStrings", "YES"); shot("65-double-today")
        tap("Topics Topics"); XCTAssertTrue(button("Peace Peace").waitForExistence(timeout: 8)); shot("66-double-topics")
        tap("Peace Peace"); XCTAssertTrue(button("Subscribe for").waitForExistence(timeout: 10)); shot("67-double-plus")
        tap("Close Close"); back()
        tap("Styles Styles"); shot("68-double-styles"); back()
        tap("Settings Settings"); XCTAssertTrue(button("Send feedback Send feedback").exists); shot("69-double-settings")
    }

    /// The simulator has no email app, so this must end on our help page.
    func testFeedbackAlwaysOpensSomething() {
        start("-reset", "-skipWelcome")
        tap("Settings"); tap("Send feedback")
        XCTAssertTrue(XCUIApplication(bundleIdentifier: "com.apple.mobilesafari").wait(for: .runningForeground, timeout: 30), "Nothing opened"); shot("63-feedback")
    }

    func testNothingToRestore() {
        start("-reset", "-skipWelcome")
        tap("Settings"); tap("Restore purchase")
        XCTAssertTrue(app.alerts[t("No purchase found")].waitForExistence(timeout: 20)); shot("62-nothing-to-restore")
    }
}

/// Runs first after a clean install, because an iPhone asks about notifications only once.
final class RefusalTests: AppCase {
    func testRefusedNotifications() throws {
        start("-reset", "-skipWelcome", "-plus", "yearly")
        tap("Reminder"); turnReminderOn()
        guard answerPermission("Don’t Allow") else { throw XCTSkip("This iPhone was asked before") }
        XCTAssertTrue(app.staticTexts[t("Notifications are off for Verse Archway")].waitForExistence(timeout: 8)); shot("18-refused")
        back()
        XCTAssertTrue(button("Reminder").label.contains(t("Off")), "Says Off while nothing can arrive"); shot("18b-today-refused")
        tap("Reminder"); tap("Open iPhone Settings")
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 10)); Thread.sleep(forTimeInterval: 2); shot("18c-iphone-settings")
        let allow = settings.switches.firstMatch
        guard allow.waitForExistence(timeout: 25) else {
            // iPhone Settings often stays blank in a simulator. The rest is then skipped, not passed, and is tried on a real iPhone.
            app.activate()
            XCTAssertTrue(app.staticTexts[t("Notifications are off for Verse Archway")].waitForExistence(timeout: 8), "Still honest after coming back")
            throw XCTSkip("iPhone Settings stayed blank, so allowing notifications again was not tested")
        }
        (allow.switches.firstMatch.exists ? allow.switches.firstMatch : allow).tap()
        app.activate()
        XCTAssertTrue(app.staticTexts[t("One notification a day with the verse in it. Nothing else, ever.")].waitForExistence(timeout: 8), "Works without asking again")
        shot("18d-allowed-again")
    }
}

/// Taps at random for five minutes. The same taps every time, so a crash can be repeated.
final class RandomTapTests: AppCase {
    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state ^ (state >> 31)
        }
    }

    func testFiveMinutesOfRandomTaps() {
        var dice = Dice(state: 20261224)
        start("-reset")
        let end = Date.now.addingTimeInterval(300)
        var taps = 0
        while Date.now < end {
            if app.state != .runningForeground {
                XCTAssertNotEqual(app.state, .notRunning, "Crashed after \(taps) taps")
                app.activate()
            }
            // Stays clear of the edges, where swipes belong to the iPhone.
            let point = CGVector(dx: .random(in: 0.05...0.95, using: &dice), dy: .random(in: 0.07...0.95, using: &dice))
            app.coordinate(withNormalizedOffset: point).tap()
            taps += 1
            if taps % 15 == 0 { app.swipeUp() }
        }
        app.activate()
        XCTAssertEqual(app.state, .runningForeground)
        shot("70-after-\(taps)-taps")
        start(); XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 8), "Opens normally afterwards")
    }
}
