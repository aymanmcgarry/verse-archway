#if DEBUG
import ArchwayCore
import Foundation

/// Switches used only by the automatic tests. Not part of the App Store build.
enum Debug {
    private static let args = ProcessInfo.processInfo.arguments

    private static func value(_ name: String) -> String? {
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static let variant = value("-variant") ?? ""
    static let auto = args.contains("-auto")
    static var plus: PlusState? { value("-plus").flatMap(PlusState.init) }

    static var hasWidget: Bool { args.contains("-hasWidget") }

    /// Hears no news about Plus and sets no timer, so only coming back to the app can make it look.
    static var isDeaf: Bool { args.contains("-deaf") }

    static var date: Date? {
        value("-date").flatMap {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd HH:mm"
            return f.date(from: $0)
        }
    }

    static func prepare(_ store: ChoicesStore) {
        if args.contains("-reset") { store.choices = Choices(); store.plus = .none; store.otherBibleUntil = nil; store.owesEndedMessage = false; store.favorites = Favorites() }
        // Keeps the Plus page from opening by itself in tests of other things.
        if args.contains("-reset") { store.sawPlusPage = !args.contains("-newUser") }
        var c = store.choices
        if args.contains("-skipWelcome") { c.finishedWelcome = true }
        if let t = value("-topic") { c.topic = Topic(rawValue: t) }
        if let s = value("-style").flatMap(ArchStyle.init) { c.style = s }
        if value("-bible") == "web" { c.bible = .worldEnglish }
        store.choices = c
        if let was = value("-wasPlus").flatMap(PlusState.init) { store.plus = was }
    }
}
#endif
