import Foundation
import UserNotifications

@MainActor
enum DailyCheckInNotificationManager {
    static let identifier = "bm.daily-check-in"
    static func refresh(enabled: Bool, time: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard enabled else { return true }
        guard await MilestoneNotificationManager.shared.requestAuthorization() else { return false }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "A little moment from today")
        content.body = String(localized: "Take a quiet minute to save one sweet detail from your baby’s day.")
        content.sound = .default; content.threadIdentifier = "daily-check-in"
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
        do { try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)); return true }
        catch { return false }
    }
}
