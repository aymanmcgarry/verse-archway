import ArchwayCore
import UserNotifications

enum Reminders {
    static func ask() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// What the user has allowed. nil when the iPhone gives no answer within 4 seconds, so nothing in the app waits forever.
    static func permission() async -> UNAuthorizationStatus? {
        await withCheckedContinuation { continuation in
            let answer = FirstAnswer(continuation)
            UNUserNotificationCenter.current().getNotificationSettings { answer.give($0.authorizationStatus) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 4) { answer.give(nil) }
        }
    }

    /// Replaces every waiting reminder. Runs each time the app opens, which keeps 60 days ahead filled.
    static func schedule(_ choices: Choices) async {
        // Until the first reminder is switched on, the app never talks to the iPhone's notifications.
        let everOn = "remindersEverOn"
        if choices.reminderOn || choices.nightReminderOn { UserDefaults.standard.set(true, forKey: everOn) }
        guard UserDefaults.standard.bool(forKey: everOn) else { return }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        for request in requests(choices) {
            if Task.isCancelled { return }
            try? await center.add(request)
        }
    }

    /// What the iPhone is asked to show, one for each day.
    static func requests(_ choices: Choices, from now: Date = .now) -> [UNNotificationRequest] {
        ReminderPlan.items(from: now, choices: choices).enumerated().map { i, item in
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: item.date, repeats: false)
            return UNNotificationRequest(identifier: "day\(i)", content: content, trigger: trigger)
        }
    }
}

/// Passes on the first answer and ignores the rest.
private final class FirstAnswer: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<UNAuthorizationStatus?, Never>?

    init(_ continuation: CheckedContinuation<UNAuthorizationStatus?, Never>) { self.continuation = continuation }

    func give(_ status: UNAuthorizationStatus?) {
        lock.lock()
        defer { lock.unlock() }
        continuation?.resume(returning: status)
        continuation = nil
    }
}
