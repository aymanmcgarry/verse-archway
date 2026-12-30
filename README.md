# Verse Archway

A daily Bible verse on the iPhone Lock Screen and Home Screen. iOS 18 and later, SwiftUI, no third-party code, no server.

- `ArchwayCore`: the verses and the rules for which one shows when. Test with `swift test`.
- `Shared`: colors, fonts, arches and widget drawings, used by the app and the widgets.
- `App`, `Widgets`: the screens and the widget extension.
- `project.yml`: makes the Xcode project with [XcodeGen](https://github.com/yonaskolb/XcodeGen). Run `xcodegen generate`.
- `Plus.storekit`: test prices for the simulator.
- The "Build and test" action is started by hand. It runs `Tools/test.sh` on iOS 26 and iOS 27 and saves pictures and logs to the `ci-results-26` and `ci-results-27` branches.
- `Tools/check_verses.py` compares every verse with the source texts.
- `App/BibleText`: the whole Bible in both texts, one small file per book, made by `Tools/make_bible.py`.
- `Tools/make_icons.py` draws the app icon in each style.

## Links for the App Store
- Privacy: https://jobcatcherapp.com/privacy/verse-archway
- Help: https://jobcatcherapp.com/support/verse-archway
- Terms: https://jobcatcherapp.com/terms

## Sources and licenses
- King James Version and World English Bible text: public domain in the US, from [open-bibles](https://github.com/seven1m/open-bibles).
- Newsreader and Figtree fonts: SIL Open Font License, copies in `Shared/Fonts`.

## New each month
Each month one App Store update adds a topic and a style. They wait in [Upcoming](Upcoming/README.md), outside the app, with at least 2 months ready at any time. `python3 Tools/add_month.py` moves the next one in.

## Other languages

Spanish, Portuguese and Japanese are translated but not in the app. See [Languages](Languages/README.md).
