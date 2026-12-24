import XCTest

/// The screens for the App Store page. Runs only on the phone called "store" in Tools/test.sh.
final class StorePictures: AppCase {
    func testStoreScreens() {
        let psalm23 = "2026-03-12 09:41"
        start("-reset", "-skipWelcome", date: psalm23); shot("today")
        tap("Share"); XCTAssertTrue(button("Share picture").waitForExistence(timeout: 10)); shot("share")
        start("-reset", "-skipWelcome", "-plus", "yearly", "-topic", "Peace", date: psalm23)
        tap("Topics"); shot("topics"); back()
        tap("Styles"); shot("styles")
    }
}
