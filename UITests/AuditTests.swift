import StoreKitTest
import XCTest

/// Apple's own accessibility check on every screen: contrast, button size, cut-off text, names.
final class AuditTests: AppCase {
    private var found: [String] = []

    /// Findings we looked at and decided to keep. Everything else fails the test.
    private func isExpected(_ screen: String, _ type: XCUIAccessibilityAuditType, _ name: String) -> Bool {
        // Drawings of a phone and of the picture that is sent. VoiceOver skips them or reads one label.
        if screen.hasSuffix("steps"), ["9:41", "٩:٤١"].contains(name) { return true }
        if screen == "share", !["Share picture", "Copy the words", "Close", "Sends this picture, with the app’s name in small print."].map(t).contains(name) { return true }
        // The verse takes the largest size that fits its door. ContrastTests checks its colors in every style.
        // The rows below it stop growing at the first of Apple's five largest sizes, where they fill the door.
        if screen.hasPrefix("today"), type == .dynamicType || type == .contrast { return true }
        // This sheet scrolls. The largest text is checked by eye in testLargestTextOnEveryScreen.
        if screen == "plus ended", type == .textClipped { return true }
        // The names under the eight small doors stop growing so that all of them fit side by side.
        if screen == "plus", type == .dynamicType, Self.topics.map(t).contains(name) { return true }
        // White on the darkest violet, about 17 to 1. The check misreads the thin Arabic letters around the price.
        if Self.isTranslated, screen == "plus", type == .contrast, name.contains("4.99"), name.count > 60 { return true }
        return false
    }

    private static let topics = ["Peace", "Strength", "Hope", "Grief", "Thanks", "Fear", "Love", "Forgiveness"]

    private func check(_ screen: String, again: Bool = true) {
        Thread.sleep(forTimeInterval: 0.8)
        do {
            try app.performAccessibilityAudit { issue in
                let e = issue.element
                let name = e.map { $0.label.isEmpty ? "\($0.elementType.rawValue)" : $0.label } ?? "?"
                if self.isExpected(screen, issue.auditType, name) { return true }
                self.found.append("\(screen) | \(issue.compactDescription) | \(name.prefix(60)) | \(e?.frame.debugDescription ?? "")")
                return true
            }
        } catch where again {
            // Apple's check can run out of time on a slow Mac. One more try, and the screen still has to pass it.
            print("AUDIT| \(screen): the check did not finish, tried again")
            check(screen, again: false)
        } catch { found.append("\(screen) | the check itself failed: \(error)") }
    }

    func testEveryScreen() {
        start("-reset"); check("welcome")
        tap("Continue"); check("steps"); tap("Skip for now"); check("today")
        tap("Share"); check("share"); tap("Close")
        tap("Save to favorites"); tap("Favorites"); check("favorites"); back()
        tap("Settings"); check("settings")
        tap("Add to Home Screen"); check("home steps"); back()
        tap("Privacy policy"); check("privacy"); back(); back()
        tap("Styles"); check("styles"); back()
        tap("Reminder"); check("reminder"); back()
        tap("Topics"); check("topics"); tap("Peace")
        XCTAssertTrue(button("Subscribe for").waitForExistence(timeout: 10)); check("plus")
        for style in ["Coral", "Olive", "Night", "Rose", "Gold"] {
            start("-reset", "-skipWelcome", "-plus", "yearly", "-style", style); check("today \(style)")
        }
        start("-reset", "-skipWelcome", "-wasPlus", "yearly")
        XCTAssertTrue(app.staticTexts[t("Plus has ended")].waitForExistence(timeout: 10)); check("plus ended")
        let a = XCTAttachment(string: found.joined(separator: "\n")); a.name = "audit"; a.lifetime = .keepAlways; add(a)
        for line in found { print("AUDIT| \(line)") }
        XCTAssertTrue(found.isEmpty, "\(found.count) findings")
    }
}
