import Foundation
import UserNotifications

/// Schedules local push reminders for the baby's upcoming developmental milestones.
/// Grounded entirely in the bundled `MilestoneSeedData` — no server, no guessing.
@MainActor
final class MilestoneNotificationManager: NSObject, ObservableObject {
    static let shared = MilestoneNotificationManager()

    static let identifierPrefix = "bm.milestone."
    /// Stay comfortably under the system's ~64 pending-local-notification budget,
    /// even when several babies each have reminders scheduled at once.
    private static let maxScheduled = 16

    private static func identifierPrefix(for baby: Baby) -> String {
        identifierPrefix + baby.id.uuidString + "."
    }

    private override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    /// Current authorization status without prompting.
    func currentAuthorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Requests permission if not already decided. Returns whether alerts are allowed.
    @discardableResult
    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                NSLog("BabyMeter: notification authorization request failed: \(error)")
                return false
            }
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    /// Cancels this baby's scheduled milestone reminders, and — if `enabled` — requests
    /// permission (when needed) and reschedules them for this baby's future milestones.
    /// Other babies' reminders are left untouched.
    func refreshReminders(for baby: Baby, enabled: Bool) async {
        await cancelReminders(for: baby)
        guard enabled else { return }
        let granted = await requestAuthorization()
        guard granted else { return }
        await scheduleReminders(for: baby)
    }

    /// Cancels only the given baby's pending reminders.
    func cancelReminders(for baby: Baby) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let prefix = Self.identifierPrefix(for: baby)
        let ids = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// Cancels every scheduled milestone reminder across all babies.
    func cancelAllReminders() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func scheduleReminders(for baby: Baby) {
        let now = Date.now
        let upcoming = MilestoneSeedData.all
            .filter { targetDate(for: $0.ageMonths, dateOfBirth: baby.dateOfBirth) > now }
            .sorted { $0.ageMonths < $1.ageMonths }
            .prefix(Self.maxScheduled)

        let center = UNUserNotificationCenter.current()
        for milestone in upcoming {
            let request = reminderRequest(for: milestone, baby: baby)
            center.add(request) { error in
                if let error {
                    NSLog("BabyMeter: failed to schedule milestone reminder: \(error)")
                }
            }
        }
    }

    private func reminderRequest(for milestone: Milestone, baby: Baby) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "\(baby.name)'s next milestone"
        content.body = "Around \(milestone.ageLabel), babies often start to \(milestone.description.lowercased()). Every baby has their own pace — this is just a gentle heads up, not a deadline."
        content.sound = .default
        content.threadIdentifier = "milestone-reminders"

        let fireDate = targetDate(for: milestone.ageMonths, dateOfBirth: baby.dateOfBirth)
        var components = Calendar.current.dateComponents([.year, .month, .day], from: fireDate)
        components.hour = 9
        components.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)

        return UNNotificationRequest(
            identifier: Self.identifierPrefix(for: baby) + milestone.id,
            content: content,
            trigger: trigger
        )
    }

    /// Converts a milestone's age-in-months into a calendar date relative to the baby's birth date.
    private func targetDate(for ageMonths: Double, dateOfBirth: Date) -> Date {
        let days = Int((ageMonths * 30.44).rounded())
        return Calendar.current.date(byAdding: .day, value: days, to: dateOfBirth) ?? dateOfBirth
    }
}

extension MilestoneNotificationManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .badge]
    }
}
