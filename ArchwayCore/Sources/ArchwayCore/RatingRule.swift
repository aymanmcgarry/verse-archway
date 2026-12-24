import Foundation

/// When Apple's rating request may appear. It is the same for everyone, whatever they think of the app.
public enum RatingRule {
    static let daysBeforeFirst = 3
    static let daysBetween = 120

    /// Only for someone who has had the app for a few days, and at most three times a year.
    public static func mayAsk(firstDay: Date?, lastAsked: Date?, now: Date) -> Bool {
        guard let firstDay, now.timeIntervalSince(firstDay) >= Double(daysBeforeFirst) * 86400 else { return false }
        guard let lastAsked else { return true }
        return now.timeIntervalSince(lastAsked) >= Double(daysBetween) * 86400
    }
}
