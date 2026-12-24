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
