import XCTest

/// The screens for the App Store page. Runs only on the phone called "store" in Tools/test.sh.
final class StorePictures: AppCase {
    func testStoreScreens() {
        let psalm23 = "2026-03-12 09:41"
        start("-reset", "-skipWelcome", date: psalm23); shot("today")
        tap("More for this verse"); tap("Read the whole chapter"); XCTAssertTrue(app.navigationBars["Psalm 23"].waitForExistence(timeout: 8)); shot("chapter"); back()
        tap("More for this verse"); tap("Make a wallpaper"); XCTAssertTrue(button("Save wallpaper").waitForExistence(timeout: 15)); shot("wallpaper")
        start("-reset", "-skipWelcome", "-plus", "yearly", "-topic", "Peace", date: psalm23)
        tap("Topics"); shot("topics"); back()
        tap("Styles"); shot("styles")
    }
}
