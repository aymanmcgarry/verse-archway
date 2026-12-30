import StoreKitTest
import XCTest

/// Apple's own accessibility check on every screen: contrast, button size, cut-off text, names.
final class AuditTests: AppCase {
    private var found: [String] = []

    /// Findings we looked at and decided to keep. Everything else fails the test.
    private func isExpected(_ screen: String, _ type: XCUIAccessibilityAuditType, _ name: String) -> Bool {
        // Drawings of a phone and of the picture that is sent. VoiceOver skips them or reads one label.
        if screen.hasSuffix("steps"), name == "9:41" { return true }
        if screen == "wallpaper", !["Save wallpaper", "Close"].contains(name), !name.hasPrefix("Choose Save Image") { return true }
        // Looked at on Dec 30, 2026. The check measures the color of a picture beside dark words on white or lavender.
        if type == .contrast, screen == "styles" && name == "Your own photo" || screen == "icons" && name == "Cobalt" { return true }
        // The search field has one line, and a topic may shrink to stay on one line.
        if screen == "books", type == .textClipped { return true }
        if screen == "day", type == .textClipped, Self.topics.contains(name) { return true }
        // These grow, but stop at a size at which they still fit. testLargestTextOnEveryScreen has their pictures.
        if type == .dynamicType, screen == "chapter" && name == "Today’s English" || screen == "topics" && Self.topics.contains(name) || screen == "preview" { return true }
        // Small widgets, drawn as on the Home Screen.
        if screen == "preview", name != "Get it with Plus", type != .contrast { return true }
        if screen == "share", !["Share picture", "Copy the words", "Close"].contains(name), !name.hasPrefix("Sends this") { return true }
        // The verse takes the largest size that fits its door. ContrastTests checks its colors in every style.
        // The rows below it stop growing at the first of Apple's five largest sizes, where they fill the door.
        if screen.hasPrefix("today"), type == .dynamicType || type == .contrast { return true }
        // This sheet scrolls. The largest text is checked by eye in testLargestTextOnEveryScreen.
        if screen == "plus ended", type == .textClipped { return true }
        // The names under the eight small doors stop growing so that all of them fit side by side.
        if screen == "plus", type == .dynamicType, Self.topics.contains(name) { return true }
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
                // A row that is still below the end of the screen has no colors to measure.
                if issue.auditType == .contrast, let frame = e?.frame, frame.maxY > self.app.frame.maxY + 1 { return true }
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
        tap("Read the Bible"); check("books"); tap("Ruth"); check("chapters"); tap("Chapter 1"); check("chapter"); back(); back(); back()
        tap("Settings"); tap("App icon"); check("icons"); back(); back()
        tap("More for this verse"); tap("Make a wallpaper"); XCTAssertTrue(button("Save wallpaper").waitForExistence(timeout: 15)); check("wallpaper"); tap("Close")
        tap("Topics"); check("topics"); tap("Follow your day"); XCTAssertTrue(button("Get it with Plus").waitForExistence(timeout: 8)); check("preview"); tap("Close"); tap("Peace"); toPrices()
        XCTAssertTrue(button("Subscribe for").waitForExistence(timeout: 10)); check("plus")
        for style in ["Coral", "Olive", "Night", "Rose", "Gold"] {
            start("-reset", "-skipWelcome", "-plus", "yearly", "-style", style); check("today \(style)")
        }
        start("-reset", "-skipWelcome", "-plus", "yearly", "-followsDay"); tap("Topics"); tap("Choose the topics"); check("day")
        start("-reset", "-skipWelcome", "-wasPlus", "yearly")
        XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10)); check("plus ended")
        let a = XCTAttachment(string: found.joined(separator: "\n")); a.name = "audit"; a.lifetime = .keepAlways; add(a)
        for line in found { print("AUDIT| \(line)") }
        XCTAssertTrue(found.isEmpty, "\(found.count) findings")
    }
}
