import Foundation
import SwiftData
import UserNotifications

enum RetentionNotificationCategory: String, CaseIterable, Sendable { case weeklyRecap, checkIn, parentTip, memory, milestone }

struct RetentionNotificationSettings: Equatable, Sendable {
    var masterEnabled = true
    var weeklyRecapEnabled = true
    var checkInEnabled = false
    var parentTipEnabled = false
    var memoryEnabled = false
    var milestoneEnabled = true
    var deliveryHour = 9
    var deliveryMinute = 0
    var quietHoursStart = 21
    var quietHoursEnd = 8

    func enabled(_ category: RetentionNotificationCategory) -> Bool {
        guard masterEnabled else { return false }
        return switch category { case .weeklyRecap: weeklyRecapEnabled; case .checkIn: checkInEnabled; case .parentTip: parentTipEnabled; case .memory: memoryEnabled; case .milestone: milestoneEnabled }
    }
}

struct RetentionNotificationPlan: Equatable, Sendable {
    let id: String
    let babyID: UUID
    let category: RetentionNotificationCategory
    let fireDate: Date
    let title: String
    let body: String
    let deepLink: String
}

/// Pure policy shared by production scheduling and unit tests.
enum RetentionNotificationPolicy {
    static func plans(babyID: UUID, moments: [TimelineMoment], settings: RetentionNotificationSettings,
                      now: Date = .now, calendar: Calendar = .current) -> [RetentionNotificationPlan] {
        guard settings.masterEnabled else { return [] }
        var result: [RetentionNotificationPlan] = []
        let scoped = moments.filter { $0.babyID == babyID && !$0.isHidden }
        let day = calendar.startOfDay(for: now)
        func nextDate(days: Int) -> Date {
            let base = calendar.date(byAdding: .day, value: days, to: day) ?? day
            var parts = calendar.dateComponents([.year, .month, .day], from: base)
            parts.hour = settings.deliveryHour; parts.minute = settings.deliveryMinute
            var date = calendar.date(from: parts) ?? base
            let hour = calendar.component(.hour, from: date)
            let quiet = settings.quietHoursStart > settings.quietHoursEnd
                ? hour >= settings.quietHoursStart || hour < settings.quietHoursEnd
                : hour >= settings.quietHoursStart && hour < settings.quietHoursEnd
            if quiet { date = calendar.date(bySettingHour: settings.quietHoursEnd, minute: 0, second: 0, of: date) ?? date }
            return date <= now ? (calendar.date(byAdding: .day, value: 1, to: date) ?? date) : date
        }
        let cutoff = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        // Recaps are earned by real, new Timeline data rather than mere app use.
        if settings.enabled(.weeklyRecap), scoped.contains(where: { $0.createdAt >= cutoff }) {
            result.append(plan("weekly", .weeklyRecap, nextDate(days: 7), "Your week together", "New moments are ready in your weekly recap.", "babymeter://timeline", babyID))
        }
        if settings.enabled(.checkIn) { result.append(plan("checkin", .checkIn, nextDate(days: 1), "A little moment from today", "Save one sweet detail from today.", "babymeter://add?kind=checkIn", babyID)) }
        if settings.enabled(.parentTip) { result.append(plan("tip", .parentTip, nextDate(days: 2), "A gentle idea", "A new age-matched idea is waiting.", "babymeter://today?card=tip", babyID)) }
        if settings.enabled(.memory) { result.append(plan("memory", .memory, nextDate(days: 3), "A memory to keep", "Add a moment when it feels right.", "babymeter://add?kind=moment", babyID)) }
        // One app-generated reminder per calendar day. Priority is explicit and deterministic.
        var occupied = Set<Date>()
        return result.sorted { $0.category.rawValue < $1.category.rawValue }.filter { occupied.insert(calendar.startOfDay(for: $0.fireDate)).inserted }
    }

    private static func plan(_ suffix: String, _ category: RetentionNotificationCategory, _ date: Date, _ title: String, _ body: String, _ link: String, _ babyID: UUID) -> RetentionNotificationPlan {
        .init(id: "bm.retention.\(babyID.uuidString).\(suffix)", babyID: babyID, category: category, fireDate: date, title: title, body: body, deepLink: link)
    }
}

@MainActor
final class RetentionNotificationCoordinator {
    static let shared = RetentionNotificationCoordinator()

    func refresh(baby: Baby, moments: [TimelineMoment], settings: RetentionNotificationSettings, modelContext: ModelContext, now: Date = .now) async {
        let prefix = "bm.retention.\(baby.id.uuidString)."
        let center = UNUserNotificationCenter.current()
        let plans = RetentionNotificationPolicy.plans(babyID: baby.id, moments: moments, settings: settings, now: now)
        let wanted = Set(plans.map(\.id))
        let stale = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) && !wanted.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        // History reflects app policy even when permission is denied; it is an in-app center, not an OS delivery log.
        for plan in plans { upsertHistory(plan, in: modelContext) }
        try? modelContext.save()
        guard await MilestoneNotificationManager.shared.requestAuthorization() else { return }
        for plan in plans {
            let content = UNMutableNotificationContent(); content.title = plan.title; content.body = plan.body; content.sound = .default
            content.threadIdentifier = "retention-\(plan.category.rawValue)"
            content.userInfo = ["deepLink": plan.deepLink, "babyID": plan.babyID.uuidString, "category": plan.category.rawValue]
            let interval = max(1, plan.fireDate.timeIntervalSince(now))
            try? await center.add(.init(identifier: plan.id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)))
        }
    }

    private func upsertHistory(_ plan: RetentionNotificationPlan, in context: ModelContext) {
        let id = plan.id
        let descriptor = FetchDescriptor<NotificationHistoryItem>(predicate: #Predicate { $0.notificationID == id })
        if let item = try? context.fetch(descriptor).first { item.createdAt = plan.fireDate; item.title = plan.title; item.message = plan.body; return }
        let item = NotificationHistoryItem(babyID: plan.babyID, category: plan.category.rawValue, title: plan.title, message: plan.body, createdAt: plan.fireDate)
        item.notificationID = plan.id; context.insert(item)
    }
}
