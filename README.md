# Verse Archway

A daily Bible verse on the iPhone Lock Screen and Home Screen. iOS 17 and later, SwiftUI, no third-party code, no server.

- `ArchwayCore`: the verses and the rules for which one shows when. Test with `swift test`.
- `Shared`: colors, fonts, arches and widget drawings, used by the app and the widgets.
- `App`, `Widgets`: the screens and the widget extension.
- `project.yml`: makes the Xcode project with [XcodeGen](https://github.com/yonaskolb/XcodeGen). Run `xcodegen generate`.
- `Plus.storekit`: test prices for the simulator.
- The "Build and test" action is started by hand. It saves pictures and logs to the `ci-results` branch.

## Before the App Store
- Fill in `Links.contact` in `App/SettingsView.swift` with a support address.
- Put the privacy policy on a web page and give Apple the link.

## Sources and licenses
- King James Version and World English Bible text: public domain in the US, from [open-bibles](https://github.com/seven1m/open-bibles).
- Newsreader and Figtree fonts: SIL Open Font License, copies in `Shared/Fonts`.
