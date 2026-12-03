import Foundation

/// Local-only diagnostics. Events intentionally contain no user, baby, note, or receipt data.
struct BillingEvent: Codable, Equatable {
    let name: String
    let plan: String?
    let date: Date
}

final class BillingEventRecorder: @unchecked Sendable {
    static let shared = BillingEventRecorder()
    private static let allowed = [
        "paywall_viewed", "paywall_shown_after_onboarding", "paywall_shown_existing_user_migration",
        "paywall_shown_after_first_moment_trial", "product_selected", "trial_purchase_started",
        "purchase_started", "purchase_completed", "purchase_cancelled", "purchase_failed",
        "restore_started", "restore_completed", "entitlement_confirmed", "manage_opened"
    ]
    static func isAllowed(_ name: String) -> Bool { allowed.contains(name) }
    private let url: URL
    private let queue = DispatchQueue(label: "com.babymeter.billing-events")

    init(url: URL? = nil) {
        self.url = url ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("billing-events.json")
    }
    func record(_ name: String, plan: StorePlan? = nil) {
        guard Self.isAllowed(name) else { return }
        queue.async { [url] in
            var events = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([BillingEvent].self, from: $0) } ?? []
            events.append(BillingEvent(name: name, plan: plan?.rawValue, date: .now))
            events = Array(events.suffix(100))
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let data = try? JSONEncoder().encode(events) { try? data.write(to: url, options: .atomic) }
        }
    }
}
