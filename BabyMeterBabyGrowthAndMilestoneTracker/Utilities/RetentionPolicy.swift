import Foundation
import SwiftData

struct LocalRetentionPolicy: Equatable {
    enum Duration: String, CaseIterable, Identifiable { case forever, oneYear, sixMonths; var id: String { rawValue }
        var title: String { switch self { case .forever: "Keep forever"; case .oneYear: "1 year"; case .sixMonths: "6 months" } }
        var months: Int? { self == .forever ? nil : (self == .oneYear ? 12 : 6) }
    }
    var timeline: Duration = .forever
    var notificationHistory: Duration = .sixMonths
}

enum LocalRetentionService {
    static func cutoff(for duration: LocalRetentionPolicy.Duration, now: Date = .now, calendar: Calendar = .current) -> Date? {
        duration.months.flatMap { calendar.date(byAdding: .month, value: -$0, to: now) }
    }

    /// Applies only to derived history. Baby records, photos, Timeline and purchases are never deleted automatically.
    @MainActor static func pruneNotificationHistory(in context: ModelContext, duration: LocalRetentionPolicy.Duration, now: Date = .now) throws {
        guard let cutoff = cutoff(for: duration, now: now) else { return }
        let descriptor = FetchDescriptor<NotificationHistoryItem>(predicate: #Predicate { $0.createdAt < cutoff })
        try context.fetch(descriptor).forEach(context.delete)
        try context.save()
    }
}
