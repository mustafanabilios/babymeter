import Foundation
import RevenueCat
import UIKit

enum ProductID {
    static let lifetime = "lifetime"
    static let monthly = "premium_monthly"
    static let annual = "premium_annual"
}

enum EntitlementID { static let premium = "premium"; static let pro = premium }
enum StorePlan: String, CaseIterable, Identifiable { case lifetime, monthly, annual; var id: String { rawValue } }
enum TrialEligibilityState: Equatable { case loading, eligible, ineligible }

enum SubscriptionPresentation: Equatable {
    case none, trial(StorePlan), lifetime, monthly, annual, lifetimeAndRecurring, billingIssue, expired
    var title: String {
        switch self {
        case .none: String(localized: "No active plan")
        case .trial(.monthly): String(localized: "Monthly trial")
        case .trial(.annual): String(localized: "Annual trial")
        case .trial: String(localized: "Trial")
        case .lifetime: String(localized: "Lifetime Access")
        case .monthly: String(localized: "Monthly Premium")
        case .annual: String(localized: "Annual Premium")
        case .lifetimeAndRecurring: String(localized: "Lifetime + subscription")
        case .billingIssue: String(localized: "Billing issue")
        case .expired: String(localized: "Subscription expired")
        }
    }
}

@MainActor @Observable
final class StoreManager: NSObject, PurchasesDelegate {
    static let shared = StoreManager()
    private(set) var packages: [StorePlan: Package] = [:]
    private(set) var eligibility: [StorePlan: TrialEligibilityState] = [.monthly: .loading, .annual: .loading]
    private(set) var isLoadingProducts = false
    private(set) var isRefreshingCustomerInfo = true
    private(set) var isProcessing = false
    private(set) var purchaseErrorMessage: String?
    private(set) var paidEntitlementActive = false
    private(set) var activeProductID: String?
    private(set) var expirationDate: Date?
    private(set) var willRenew = false
    private(set) var hasBillingIssue = false
    private(set) var managementURL: URL?
    private(set) var isAppleTrialActive = false
    private var started = false
    private let events: BillingEventRecorder

    init(events: BillingEventRecorder = .shared) {
        self.events = events
        super.init()
    }

    var lifetimePackage: Package? { packages[.lifetime] }
    var lifetimePriceString: String? { price(for: .lifetime) }
    var hasLifetimeAccess: Bool { paidEntitlementActive && activeProductID == ProductID.lifetime }
    var hasPremiumAccess: Bool { paidEntitlementActive }
    var hasRecurringProduct: Bool { activeProductID == ProductID.monthly || activeProductID == ProductID.annual }
    var currentPlan: StorePlan? { activeProductID.flatMap { ProductID.plan(for: $0) } }
    var trialEndDate: Date? { isAppleTrialActive ? expirationDate : nil }
    var canManageSubscription: Bool { hasRecurringProduct || managementURL != nil }
    var annualSavingsText: String? {
        guard let monthly = packages[.monthly]?.storeProduct.price,
              let annual = packages[.annual]?.storeProduct.price else { return nil }
        let year = monthly * 12
        guard year > 0, annual < year else { return String(localized: "Best value") }
        let percent = NSDecimalNumber(decimal: (1 - annual / year) * 100).intValue
        return percent > 0 ? String(localized: "Save \(percent)% compared with monthly") : String(localized: "Best value")
    }
    var presentation: SubscriptionPresentation {
        if hasBillingIssue { return .billingIssue }
        guard paidEntitlementActive else { return expirationDate == nil ? .none : .expired }
        if isAppleTrialActive, let currentPlan { return .trial(currentPlan) }
        if activeProductID == ProductID.lifetime { return .lifetime }
        if activeProductID == ProductID.annual { return .annual }
        if activeProductID == ProductID.monthly { return .monthly }
        return .lifetime
    }

    func start() async {
        if !started {
            started = true
            Purchases.shared.delegate = self
            NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
                Task { @MainActor in await StoreManager.shared.refreshEntitlements() }
            }
        }
        await refreshEntitlements()
        await loadProducts()
    }

    func price(for plan: StorePlan) -> String? { packages[plan]?.storeProduct.localizedPriceString }
    func package(for plan: StorePlan) -> Package? { packages[plan] }
    func trialEligibility(for plan: StorePlan) -> TrialEligibilityState { eligibility[plan] ?? .ineligible }

    func loadProducts() async {
        isLoadingProducts = true; purchaseErrorMessage = nil
        defer { isLoadingProducts = false }
        do {
            guard let offering = try await Purchases.shared.offerings().current else { throw StoreError.offeringsUnavailable }
            packages.removeAll()
            for package in offering.availablePackages {
                let productID = package.storeProduct.productIdentifier
                if let plan = PackageResolver.plan(packageIdentifier: package.identifier, productIdentifier: productID) { packages[plan] = package }
            }
            guard !packages.isEmpty else { throw StoreError.offeringsUnavailable }
            await refreshTrialEligibility()
        } catch { purchaseErrorMessage = calmMessage(for: error) }
    }

    func refreshTrialEligibility() async {
        let ids = [StorePlan.monthly, .annual].compactMap { packages[$0]?.storeProduct.productIdentifier }
        guard !ids.isEmpty else { eligibility = [.monthly: .ineligible, .annual: .ineligible]; return }
        eligibility = [.monthly: .loading, .annual: .loading]
        let values = await Purchases.shared.checkTrialOrIntroDiscountEligibility(productIdentifiers: ids)
        for plan in [StorePlan.monthly, .annual] {
            guard let id = packages[plan]?.storeProduct.productIdentifier, let result = values[id] else { eligibility[plan] = .ineligible; continue }
            eligibility[plan] = result.status == .eligible ? .eligible : .ineligible
        }
    }

    func purchase(_ plan: StorePlan) async {
        guard let package = packages[plan] else { purchaseErrorMessage = String(localized: "That plan isn't available right now. Please try again shortly."); return }
        isProcessing = true; purchaseErrorMessage = nil
        events.record(trialEligibility(for: plan) == .eligible ? "trial_purchase_started" : "purchase_started", plan: plan)
        defer { isProcessing = false }
        do {
            let result = try await Purchases.shared.purchase(package: package)
            if result.userCancelled { events.record("purchase_cancelled", plan: plan); return }
            apply(result.customerInfo)
            if !paidEntitlementActive {
                purchaseErrorMessage = String(localized: "Finishing your purchase…")
                for _ in 0..<3 where !paidEntitlementActive {
                    try? await Task.sleep(for: .seconds(1)); await refreshEntitlements()
                }
            }
            if paidEntitlementActive { events.record("purchase_completed", plan: plan); events.record("entitlement_confirmed", plan: plan) }
            else { purchaseErrorMessage = String(localized: "Your purchase is still being confirmed. Premium will unlock as soon as Apple confirms access.") }
        } catch { purchaseErrorMessage = calmMessage(for: error); events.record("purchase_failed", plan: plan) }
    }

    func purchaseLifetime() async { await purchase(.lifetime) }
    func restorePurchases() async {
        isProcessing = true; purchaseErrorMessage = nil; events.record("restore_started")
        defer { isProcessing = false }
        do {
            apply(try await Purchases.shared.restorePurchases())
            await refreshEntitlements()
            if paidEntitlementActive { events.record("restore_completed"); events.record("entitlement_confirmed", plan: currentPlan) }
            else { purchaseErrorMessage = String(localized: "No Premium purchases were found for this Apple account.") }
        } catch { purchaseErrorMessage = calmMessage(for: error); events.record("purchase_failed") }
    }

    func refreshEntitlements() async {
        isRefreshingCustomerInfo = true
        defer { isRefreshingCustomerInfo = false }
        do { apply(try await Purchases.shared.customerInfo()) } catch { }
    }

    nonisolated func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        Task { @MainActor in self.apply(customerInfo) }
    }

    func openSubscriptionManagement() {
        events.record("manage_opened")
        UIApplication.shared.open(managementURL ?? URL(string: "https://apps.apple.com/account/subscriptions")!)
    }

    private func apply(_ info: CustomerInfo) {
        let entitlement = info.entitlements[EntitlementID.premium]
        paidEntitlementActive = entitlement?.isActive == true
        activeProductID = paidEntitlementActive ? entitlement?.productIdentifier : nil
        expirationDate = entitlement?.expirationDate
        willRenew = entitlement?.willRenew == true
        hasBillingIssue = entitlement?.billingIssueDetectedAt != nil
        managementURL = info.managementURL
        isAppleTrialActive = paidEntitlementActive && entitlement?.periodType == .trial && activeProductID != ProductID.lifetime
    }

    private func calmMessage(for error: Error) -> String {
        let ns = error as NSError
        if ns.code == ErrorCode.purchaseCancelledError.rawValue { return String(localized: "Purchase cancelled. Nothing was charged.") }
        if ns.code == ErrorCode.networkError.rawValue { return String(localized: "The store couldn't connect. Check your connection and try again.") }
        return String(localized: "The store couldn't complete that request. Please try again.")
    }
    private enum StoreError: Error { case offeringsUnavailable }
}

private extension ProductID {
    static func plan(for identifier: String) -> StorePlan? {
        switch identifier { case lifetime: .lifetime; case monthly: .monthly; case annual: .annual; default: nil }
    }
}
