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
            // The door in front of the darkest photo there can be.
            let light = c.lightTop.resolve(in: EnvironmentValues()), a = Float(Arches.lightOverPhoto)
            let dimmed = Color(.sRGB, red: Double(light.red * a), green: Double(light.green * a), blue: Double(light.blue * a))
            for color in [c.ink, c.accent] { XCTAssertGreaterThanOrEqual((brightness(dimmed) + 0.05) / (brightness(color) + 0.05), 4.5, "\(style.rawValue) over a photo") }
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
                            ReminderView(), FavoritesView(), SettingsView(), PrivacyView(), DayView(), BooksView(), ChaptersView(book: Book.all[0]), ChapterView(start: Passage(book: "PSA", chapter: 23)), IconsView()]
        for page in pages { XCTAssertEqual(closures(in: page), [], "\(type(of: page))") }
        XCTAssertEqual(closures(in: RoundButton(symbol: "", label: "") {}), ["action"], "This test can see closures")
    }
}

/// "Manage subscription" must always lead somewhere, also when Apple's page does not come.
final class PlanPageTests: XCTestCase {
    func testTheFirstPressOpensApplesPage() {
        var page = PlanPage()
        XCTAssertFalse(page.press()); XCTAssertTrue(page.isShown)
    }

    func testASecondPressOpensTheAddress() {
        var page = PlanPage()
        _ = page.press(at: .now.addingTimeInterval(-5))
        XCTAssertTrue(page.press(), "The page did not come"); XCTAssertFalse(page.isShown)
        XCTAssertFalse(page.press(), "Then Apple's page gets another chance"); XCTAssertTrue(page.isShown)
    }

    func testAPageThatClosesAtOnceDidNotCome() {
        var page = PlanPage()
        _ = page.press(); page.isShown = false
        XCTAssertTrue(page.press())
    }

    func testAPageThatWasReadOpensAgain() {
        var page = PlanPage()
        _ = page.press(at: .now.addingTimeInterval(-5)); page.isShown = false
        XCTAssertFalse(page.press()); XCTAssertTrue(page.isShown)
    }
}
