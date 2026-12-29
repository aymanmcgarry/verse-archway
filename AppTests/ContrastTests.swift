@testable import VerseArchway
import ArchwayCore
import SwiftUI
import XCTest

/// The verse and its place must be easy to read on the light in every style.
final class ContrastTests: XCTestCase {
    private func brightness(_ color: Color) -> Double {
        let c = color.resolve(in: EnvironmentValues())
        return 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
    }

    func testWordsAreReadableInEveryStyle() {
        for style in ArchStyle.allCases {
            let c = ArchColors.of(style)
            for light in [c.lightTop, c.lightBottom] {
                for (words, color) in [("verse", c.ink), ("place", c.accent)] {
                    let pair = [brightness(light), brightness(color)].sorted()
                    XCTAssertGreaterThanOrEqual((pair[1] + 0.05) / (pair[0] + 0.05), 4.5, "\(style.rawValue): \(words)")
                }
            }
        }
    }
}

/// Pages that open from another page must hold no closures. SwiftUI can't compare those, and on iOS 27 it then drew
/// "Add the widget" again and again for minutes.
@MainActor final class PageTests: XCTestCase {
    private func closures(in view: Any) -> [String] {
        Mirror(reflecting: view).children.filter { "\(type(of: $0.value))".contains("->") }.map { $0.label ?? "?" }
    }

    func testPagesHoldNoClosures() {
        let pages: [Any] = [StepsView(place: .lockScreen, endsWelcome: true), StepsView(place: .homeScreen), TopicsView(), StylesView(),
                            ReminderView(), FavoritesView(), SettingsView(), PrivacyView()]
        for page in pages { XCTAssertEqual(closures(in: page), [], "\(type(of: page))") }
        XCTAssertEqual(closures(in: RoundButton(symbol: "", label: "") {}), ["action"], "This test can see closures")
    }
}
