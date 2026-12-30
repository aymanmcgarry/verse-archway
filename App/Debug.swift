#if DEBUG
import ArchwayCore
import SwiftUI

/// Switches used only by the automatic tests. Not part of the App Store build.
enum Debug {
    private static let args = ProcessInfo.processInfo.arguments

    private static func value(_ name: String) -> String? {
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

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

    /// A bright picture with a dark part, the hardest case for white words.
    static var photo: Data {
        UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 1600)).jpegData(withCompressionQuality: 0.9) { c in
            let sky = CGGradient(colorsSpace: nil, colors: [UIColor(red: 1, green: 0.95, blue: 0.8, alpha: 1).cgColor, UIColor(red: 0.98, green: 0.6, blue: 0.45, alpha: 1).cgColor] as CFArray, locations: nil)!
            c.cgContext.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: 1100), options: .drawsAfterEndLocation)
            UIColor(red: 0.16, green: 0.32, blue: 0.36, alpha: 1).setFill()
            c.cgContext.move(to: CGPoint(x: 0, y: 1150)); c.cgContext.addLine(to: CGPoint(x: 420, y: 760)); c.cgContext.addLine(to: CGPoint(x: 760, y: 1080))
            c.cgContext.addLine(to: CGPoint(x: 980, y: 880)); c.cgContext.addLine(to: CGPoint(x: 1200, y: 1120)); c.cgContext.addLine(to: CGPoint(x: 1200, y: 1600)); c.cgContext.addLine(to: CGPoint(x: 0, y: 1600))
            c.cgContext.fillPath()
        }
    }

    static func prepare(_ store: ChoicesStore) {
        if args.contains("-reset") { store.choices = Choices(); store.plus = .none; store.otherBibleUntil = nil; store.showsWordsUntil = nil; LastRead.place = nil; store.owesEndedMessage = false; store.favorites = Favorites() }
        // Keeps the Plus page from opening by itself in tests of other things.
        if args.contains("-reset") { store.sawPlusPage = !args.contains("-newUser") }
        var c = store.choices
        if args.contains("-skipWelcome") { c.finishedWelcome = true }
        if let t = value("-topic") { c.topic = Topic(rawValue: t) }
        if let s = value("-style").flatMap(ArchStyle.init) { c.style = s }
        if value("-bible") == "web" { c.bible = .worldEnglish }
        if args.contains("-followsDay") { c.followsDay = true }
        if let id = value("-kept")?.replacingOccurrences(of: "_", with: " ") { c.keptVerse = id }
        if let days = value("-learningDays").flatMap(Int.init) { c.learningSince = Calendar.current.date(byAdding: .day, value: -days, to: date ?? .now) }
        if args.contains("-ownPhoto") { c.photo = OwnPhoto.save(photo) }
        store.choices = c
        if let was = value("-wasPlus").flatMap(PlusState.init) { store.plus = was }
    }
}
#endif
