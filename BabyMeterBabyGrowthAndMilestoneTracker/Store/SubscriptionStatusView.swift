import SwiftUI

struct SubscriptionStatusView: View {
    @Bindable var store: StoreManager
    let showPlans: () -> Void

    var body: some View {
        Group {
            LabeledContent(String(localized: "Status"), value: store.presentation.title)
            switch store.presentation {
            case .trial(let plan):
                Text(String(localized: "3-day free trial active"))
                renewalRow(prefix: String(localized: "Renews at \(priceAndPeriod(for: plan)) on"))
                Button(String(localized: "Manage subscription")) { store.openSubscriptionManagement() }
            case .lifetime:
                Text(String(localized: "One-time purchase"))
                Text(String(localized: "No recurring renewal"))
            case .monthly:
                planPrice(.monthly); renewalRow(prefix: store.willRenew ? String(localized: "Renews") : String(localized: "Expires"))
                Button(String(localized: "Manage subscription")) { store.openSubscriptionManagement() }
            case .annual:
                planPrice(.annual); renewalRow(prefix: store.willRenew ? String(localized: "Renews") : String(localized: "Expires"))
                Button(String(localized: "Manage subscription")) { store.openSubscriptionManagement() }
            case .lifetimeAndRecurring:
                Text(String(localized: "Lifetime Access is active. Apple may also have an active subscription."))
                Button(String(localized: "Manage subscription")) { store.openSubscriptionManagement() }
            case .billingIssue:
                Text(String(localized: "Apple reported a billing issue. Your local data remains safe."))
                Button(String(localized: "Manage billing")) { store.openSubscriptionManagement() }
            case .expired:
                Text(String(localized: "Your previous subscription has ended.")); Button(String(localized: "View plans"), action: showPlans)
            case .none:
                Text(String(localized: "No active plan")); Button(String(localized: "View plans"), action: showPlans)
            }
            Button(String(localized: "Restore Purchases")) { Task { await store.restorePurchases() } }
            if let error = store.purchaseErrorMessage { Text(error).font(.bmBody(12)).foregroundStyle(BMColor.flagAmber) }
        }
        .task { await store.refreshEntitlements(); await store.loadProducts() }
    }

    private func priceAndPeriod(for plan: StorePlan) -> String {
        let price = store.price(for: plan) ?? String(localized: "the current price")
        return plan == .annual ? String(localized: "\(price) per year") : String(localized: "\(price) per month")
    }
    @ViewBuilder private func planPrice(_ plan: StorePlan) -> some View { Text(priceAndPeriod(for: plan)) }
    @ViewBuilder private func renewalRow(prefix: String) -> some View {
        if let date = store.expirationDate { LabeledContent(prefix) { Text(date, style: .date) } }
    }
}
