import StoreKitTest
import XCTest

/// Apple's own accessibility check on every screen: contrast, button size, cut-off text, names.
final class AuditTests: AppCase {
    private var found: [String] = []

    private func check(_ screen: String) {
        Thread.sleep(forTimeInterval: 0.8)
        do {
            try app.performAccessibilityAudit { issue in
                let e = issue.element
                let name = e.map { $0.label.isEmpty ? "\($0.elementType.rawValue)" : $0.label } ?? "?"
                self.found.append("\(screen) | \(issue.compactDescription) | \(name.prefix(60)) | \(e?.frame.debugDescription ?? "")")
                return true
            }
        } catch { found.append("\(screen) | the check itself failed: \(error)") }
    }

    func testEveryScreen() {
        start("-reset"); check("welcome")
        tap("Continue"); check("steps"); tap("Skip for now"); check("today")
        tap("Share"); check("share"); tap("Close")
        tap("Settings"); check("settings")
        tap("Add to Home Screen"); check("home steps"); back()
        tap("Privacy policy"); check("privacy"); back(); back()
        tap("Styles"); check("styles"); back()
        tap("Reminder"); check("reminder"); back()
        tap("Topics"); check("topics"); tap("Peace")
        XCTAssertTrue(button("Open everything").waitForExistence(timeout: 10)); check("plus")
        tap("1 new topic"); check("new each month")
        for style in ["Coral", "Olive", "Night", "Rose", "Gold", "Lagoon", "Garnet", "Daybreak", "Meadow", "Iris", "Summer"] {
            start("-reset", "-skipWelcome", "-plus", "yearly", "-style", style); check("today \(style)")
        }
        start("-reset", "-skipWelcome", "-wasPlus", "yearly")
        XCTAssertTrue(app.staticTexts["Plus has ended"].waitForExistence(timeout: 10)); check("plus ended")
        let a = XCTAttachment(string: found.joined(separator: "\n")); a.name = "audit"; a.lifetime = .keepAlways; add(a)
        for line in found { print("AUDIT| \(line)") }
        XCTAssertTrue(found.isEmpty, "\(found.count) findings")
    }
}
