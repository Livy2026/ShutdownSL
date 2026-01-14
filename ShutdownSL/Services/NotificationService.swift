import Foundation
import UserNotifications

final class NotificationService {
    static let shared = NotificationService()

    private init() {}

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            return granted
        } catch {
            print("Notification authorization error: \(error)")
            return false
        }
    }

    func sendFailedToKillNotification(appName: String, wifiSSID: String) {
        let content = UNMutableNotificationContent()
        content.title = "Unable to close app"
        content.body = "Cannot force close \"\(appName)\". Connected to WiFi: \(wifiSSID). Please close it manually."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to send notification: \(error)")
            }
        }
    }

    func sendAppKilledNotification(appName: String, wifiSSID: String) {
        let content = UNMutableNotificationContent()
        content.title = "App closed"
        content.body = "\"\(appName)\" was closed because WiFi \"\(wifiSSID)\" was connected."
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to send notification: \(error)")
            }
        }
    }
}
