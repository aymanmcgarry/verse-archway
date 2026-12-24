import Foundation

/// What Plus gains in one month: a topic and a style. They are already inside the app and open on the
/// first of their month, so nothing is downloaded. Each app update adds more months to the end of the list.
public struct Addition: Identifiable, Sendable {
    public let year: Int
    public let month: Int
    public let topic: Topic
    public let style: ArchStyle

    public var id: Int { year * 12 + month }

    public static let all = [
        Addition(year: 2027, month: 1, topic: .prayer, style: .lagoon),
        Addition(year: 2027, month: 2, topic: .wisdom, style: .garnet),
        Addition(year: 2027, month: 3, topic: .easter, style: .daybreak),
        Addition(year: 2027, month: 4, topic: .creation, style: .meadow),
        Addition(year: 2027, month: 5, topic: .family, style: .iris),
        Addition(year: 2027, month: 6, topic: .joy, style: .summer),
    ]

    public func isOpen(at date: Date, calendar: Calendar = .current) -> Bool { id <= Self.id(of: date, calendar) }

    public static func newThisMonth(at date: Date, calendar: Calendar = .current) -> Addition? {
        all.first { $0.id == Self.id(of: date, calendar) }
    }

    public static func coming(after date: Date, calendar: Calendar = .current) -> [Addition] {
        all.filter { !$0.isOpen(at: date, calendar: calendar) }
    }

    /// The first day of the month, for writing its name.
    public func start(calendar: Calendar = .current) -> Date {
        Self.gregorian(calendar).date(from: DateComponents(year: year, month: month, day: 1, hour: 12))!
    }

    private static func gregorian(_ calendar: Calendar) -> Calendar {
        var g = Calendar(identifier: .gregorian)
        g.timeZone = calendar.timeZone
        return g
    }

    private static func id(of date: Date, _ calendar: Calendar) -> Int {
        let c = gregorian(calendar).dateComponents([.year, .month], from: date)
        return c.year! * 12 + c.month!
    }
}

extension Topic {
    /// The topics that can be picked on this day.
    public static func open(at date: Date, calendar: Calendar = .current) -> [Topic] {
        let waiting = Addition.coming(after: date, calendar: calendar).map(\.topic)
        return allCases.filter { !waiting.contains($0) }
    }
}

extension ArchStyle {
    /// The styles that can be picked on this day.
    public static func open(at date: Date, calendar: Calendar = .current) -> [ArchStyle] {
        let waiting = Addition.coming(after: date, calendar: calendar).map(\.style)
        return allCases.filter { !waiting.contains($0) }
    }
}
