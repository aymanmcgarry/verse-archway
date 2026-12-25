import Foundation

/// Decides which verse shows at a given moment. The app, the widgets and the
/// reminder all ask this one place, so they always show the same verse.
public struct VerseLibrary: Sendable {
    public static let shared = VerseLibrary()

    public static let slotHours = 3
    static let slotsPerDay = 24 / slotHours

    /// Every verse in the app, in no useful order.
    public let all: [Verse]
    let daily: [Verse]
    let topics: [Topic: [Verse]]
    private let byID: [String: Verse]

    private struct File: Decodable {
        let verses: [Verse]
        let daily: [String]
        let topics: [String: [String]]
    }

    /// The phone's language, for a build that holds verses in it. Today's releases hold none.
    private struct Translation: Decodable {
        struct Row: Decodable { let id, ref, classic, classicShort: String }
        let verses: [Row]
    }

    static func translation() -> URL? {
        Bundle.main.preferredLocalizations.first.flatMap { Bundle.main.url(forResource: "verses-\($0)", withExtension: "json") }
    }

    /// With a translation, its words take the place of the King James text, and a tap shows today's English.
    init(translation: URL? = VerseLibrary.translation(), locale: Locale = .autoupdatingCurrent) {
        guard
            let url = Bundle.module.url(forResource: "verses", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let file = try? JSONDecoder().decode(File.self, from: data)
        else { fatalError("verses.json is missing or damaged") }
        var verses = file.verses
        if let translation, let data = try? Data(contentsOf: translation), let own = try? JSONDecoder().decode(Translation.self, from: data) {
            let rows = Dictionary(uniqueKeysWithValues: own.verses.map { ($0.id, $0) })
            verses = verses.map { v in
                guard let r = rows[v.id] else { return v }
                return Verse(id: v.id, ref: r.ref.withDigits(of: locale), kjv: r.classic, kjvShort: r.classicShort, web: v.web, webShort: v.webShort)
            }
        }
        let byID = Dictionary(uniqueKeysWithValues: verses.map { ($0.id, $0) })
        self.byID = byID
        all = verses
        daily = file.daily.compactMap { byID[$0] }
        topics = Dictionary(uniqueKeysWithValues: Topic.allCases.map { topic in
            (topic, (file.topics[topic.rawValue] ?? []).compactMap { byID[$0] })
        })
    }

    /// The verses with these ids, in the same order. Skips ids the app doesn't have.
    public func verses(_ ids: [String]) -> [Verse] { ids.compactMap { byID[$0] } }

    public func count(of topic: Topic) -> Int { topics[topic]?.count ?? 0 }

    /// `choices` must already be `inForce`.
    public func verse(at date: Date, choices: Choices, calendar: Calendar = .current) -> Verse {
        guard let topic = choices.topic, let list = topics[topic], !list.isEmpty else {
            return daily[Self.dayOfLeapYear(date, calendar) % daily.count]
        }
        let day = Self.dayNumber(date, calendar)
        guard choices.everyThreeHours else { return list[day % list.count] }
        let slot = calendar.component(.hour, from: date) / Self.slotHours
        return list[(day * Self.slotsPerDay + slot) % list.count]
    }

    /// The moments the verse changes, starting with `start` itself.
    public func changes(from start: Date, count: Int, choices: Choices, calendar: Calendar = .current) -> [Date] {
        var dates = [start]
        while dates.count < count {
            dates.append(nextChange(after: dates[dates.count - 1], choices: choices, calendar: calendar))
        }
        return dates
    }

    public func nextChange(after date: Date, choices: Choices, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: date)
        // Noon plus a day is always inside tomorrow, also when the clocks change.
        let tomorrow = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: today.addingTimeInterval(12 * 3600))!)
        guard choices.topic != nil, choices.everyThreeHours else { return tomorrow }
        for slot in 1..<Self.slotsPerDay {
            if let d = calendar.date(bySettingHour: slot * Self.slotHours, minute: 0, second: 0, of: today), d > date {
                return d
            }
        }
        return tomorrow
    }

    /// 0...365. February 29 has its own verse, so a date shows the same verse every year.
    static func dayOfLeapYear(_ date: Date, _ calendar: Calendar) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let c = gregorian.dateComponents([.month, .day], from: date)
        let before = [0, 31, 60, 91, 121, 152, 182, 213, 244, 274, 305, 335]
        return before[c.month! - 1] + c.day! - 1
    }

    /// Whole local days since Jan 1, 2024. Never negative.
    static func dayNumber(_ date: Date, _ calendar: Calendar) -> Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        var local = Calendar(identifier: .gregorian)
        local.timeZone = calendar.timeZone
        let day = utc.date(from: local.dateComponents([.year, .month, .day], from: date))!
        let start = utc.date(from: DateComponents(year: 2024, month: 1, day: 1))!
        return abs(Int((day.timeIntervalSince(start) / 86400).rounded()))
    }
}

public extension String {
    /// Some countries write ٣ where others write 3. Changes only the digits.
    func withDigits(of locale: Locale = .autoupdatingCurrent) -> String {
        let digits = (0...9).map { $0.formatted(.number.locale(locale)) }
        return map { c in c.isASCII ? c.wholeNumberValue.map { digits[$0] } ?? String(c) : String(c) }.joined()
    }
}
