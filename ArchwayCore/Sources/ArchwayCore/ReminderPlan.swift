import Foundation

/// The reminders to hand to the iPhone. Each one carries the verse the widget shows at that minute.
public struct ReminderPlan {
    public struct Item: Equatable {
        public let date: DateComponents
        public let title: String
        public let body: String
    }

    /// iOS keeps at most 64 waiting notifications per app.
    public static let count = 60

    public static func items(from now: Date, choices: Choices, calendar: Calendar = .current,
                             library: VerseLibrary = .shared) -> [Item] {
        // Two reminders at the same minute would be one too many.
        let times = Set((choices.reminderOn ? [choices.reminderMinutes] : []) + (choices.nightReminderOn ? [choices.nightReminderMinutes] : [])).sorted()
        guard !times.isEmpty else { return [] }
        var items: [Item] = []
        let noon = calendar.startOfDay(for: now).addingTimeInterval(12 * 3600)
        var offset = 0
        while items.count < count {
            defer { offset += 1 }
            guard let day = calendar.date(byAdding: .day, value: offset, to: noon) else { continue }
            for minutes in times where items.count < count {
                guard let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day), fire > now else { continue }
                let verse = library.verse(at: fire, choices: choices, calendar: calendar)
                items.append(Item(date: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire),
                                  title: verse.ref, body: verse.short(choices.bible)))
            }
        }
        return items
    }
}
