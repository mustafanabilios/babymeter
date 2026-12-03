import Foundation

enum PaywallModel {
    static let eyebrow = String(localized: "MADE FOR YOUR BABY'S LITTLE MOMENTS")
    static let headline = String(localized: "Keep every little moment close.")
    static let subtitle = String(localized: "One gentle place for growth, memories, and everyday support.")

    static func title(for plan: StorePlan) -> String {
        switch plan { case .lifetime: String(localized: "Lifetime Access"); case .monthly: String(localized: "Monthly"); case .annual: String(localized: "Annual") }
    }
    static func detail(for plan: StorePlan, eligibility: TrialEligibilityState, price: String?) -> String {
        let value = price ?? String(localized: "Price unavailable")
        switch plan {
        case .lifetime: return String(localized: "\(value) one time\nPay once. Keep BabyMeter forever.\nNo subscription · No renewal")
        case .monthly:
            if eligibility == .loading { return String(localized: "Checking trial eligibility…") }
            return eligibility == .eligible ? String(localized: "3 days free\nThen \(value) / month") : String(localized: "3 days free for eligible subscribers\nThen \(value) / month")
        case .annual:
            if eligibility == .loading { return String(localized: "Checking trial eligibility…") }
            return eligibility == .eligible ? String(localized: "3 days free\nThen \(value) / year") : String(localized: "\(value) / year\nCharged today")
        }
    }
    static func cta(plan: StorePlan, eligibility: TrialEligibilityState, price: String?) -> String {
        switch plan {
        case .lifetime: price.map { String(localized: "Get Lifetime Access for \($0)") } ?? String(localized: "Get Lifetime Access")
        case .monthly: eligibility == .eligible ? String(localized: "Start 3-Day Free Trial") : String(localized: "Subscribe Monthly")
        case .annual: eligibility == .eligible ? String(localized: "Start 3-Day Free Trial") : String(localized: "Subscribe Annually")
        }
    }
    static func billing(plan: StorePlan, eligibility: TrialEligibilityState, price: String?) -> String {
        let value = price ?? String(localized: "the displayed price")
        switch plan {
        case .lifetime: return String(localized: "One-time payment charged today. No recurring subscription.")
        case .monthly where eligibility == .eligible: return String(localized: "Free for 3 days, then \(value) per month. Renews automatically until cancelled.")
        case .monthly: return String(localized: "Eligible subscribers are charged after the 3-day free trial, then \(value) per month. Renews automatically until cancelled.")
        case .annual where eligibility == .eligible: return String(localized: "Free for 3 days, then \(value) per year. Renews automatically until cancelled.")
        default: return String(localized: "Payment is charged today and renews automatically until cancelled.")
        }
    }
}

enum PackageResolver {
    static func plan(packageIdentifier: String, productIdentifier: String) -> StorePlan? {
        if packageIdentifier == "$rc_lifetime" || productIdentifier == ProductID.lifetime { return .lifetime }
        if packageIdentifier == "$rc_monthly" || productIdentifier == ProductID.monthly { return .monthly }
        if packageIdentifier == "$rc_annual" || productIdentifier == ProductID.annual { return .annual }
        return nil
    }
}
