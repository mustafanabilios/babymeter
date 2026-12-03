import Foundation
import UserNotifications

@MainActor enum ParentTipNotificationManager {
    static let identifier = "bm.parent-tip"
    static func refresh(enabled: Bool, time: Date) async -> Bool {
        let center = UNUserNotificationCenter.current(); center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard enabled else { return true }
        guard await MilestoneNotificationManager.shared.requestAuthorization() else { return false }
        let content = UNMutableNotificationContent(); content.title = String(localized: "A small idea for today"); content.body = String(localized: "Open Parent Tips for a gentle, age-aware idea you can adapt to your day."); content.sound = .default; content.threadIdentifier = "parent-tips"
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        do { try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: true))); return true } catch { return false }
    }
}
