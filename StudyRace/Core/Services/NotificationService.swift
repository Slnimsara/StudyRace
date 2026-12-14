import Foundation
import UserNotifications

final class NotificationService {
    static let shared = NotificationService()
    private init() {}

    private var isEnabled: Bool {
        UserDefaults.standard.object(forKey: "studyrace.notificationsEnabled") as? Bool ?? true
    }

    // MARK: - Permission
    func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            Log.error("Notification permission failed: \(error.localizedDescription)")
            return false
        }
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    // MARK: - Timer
    func scheduleTimerEnd(after seconds: Int, title: String, body: String, identifier: String = "timer-end") {
        guard seconds > 0, isEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        add(request)
    }

    func cancelTimerEnd(identifier: String = "timer-end") {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    // MARK: - Daily reminder
    func scheduleDailyReminder(hour: Int, minute: Int) {
        guard isEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "A gentle study nudge 🌿"
        content.body = "A few focused minutes today keep your streak glowing."
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: "daily-reminder", content: content, trigger: trigger)
        add(request)
    }

    func cancelDailyReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["daily-reminder"])
    }

    // MARK: - App events
    func notifyVersion(_ version: String) {
        guard isEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "StudyRace \(version) is here ✨"
        content.body = "A new version is available. Open the app to update."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "version-\(version)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        add(request)
    }

    func notifyAnnouncement(_ title: String) {
        guard isEnabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "New from StudyRace"
        content.body = title
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "announcement-\(UUID().uuidString)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        add(request)
    }

    // MARK: - Private
    private func add(_ request: UNNotificationRequest) {
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                Log.error("Failed to schedule notification: \(error.localizedDescription)")
            }
        }
    }
}
