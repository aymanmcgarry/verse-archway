import ArchwayCore
import UserNotifications

enum Reminders {
    static func ask() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func wasNeverAsked() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
    }

    static func isRefused() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// Replaces every waiting reminder. Runs each time the app opens, which keeps 60 days ahead filled.
    static func schedule(_ choices: Choices) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        for (i, item) in ReminderPlan.items(from: .now, choices: choices).enumerated() {
            if Task.isCancelled { return }
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: item.date, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "day\(i)", content: content, trigger: trigger))
        }
    }
}
