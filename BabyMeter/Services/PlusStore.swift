import Foundation
import Observation
import RevenueCat
import StoreKit
import UIKit

enum PlanKind: String, CaseIterable, Identifiable {
    case annual, monthly, lifetime
    var id: String { rawValue }

    var productID: String {
        switch self {
        case .annual: "premium_annual"
        case .monthly: "premium_monthly"
        case .lifetime: "lifetime"
        }
    }

    var title: String {
        switch self {
        case .annual: tr("Yearly", "سنوي")
        case .monthly: tr("Monthly", "شهري")
        case .lifetime: tr("Lifetime", "مدى الحياة")
        }
    }
}

// MARK: - Paywall A/B test

/// Two different paywalls, shown 50/50 and kept per install:
/// • A "Keepsake": personal, emotional, yearly plan with a free trial (current prices).
/// • B "Simple": Free vs Plus table, one lower-priced yearly plan, no trial.
/// The shown variant is written to RevenueCat as the subscriber attribute `paywall_variant`,
/// so conversions can be compared per variant in RevenueCat → Customers.
enum PaywallVariant: String, CaseIterable {
    case keepsake = "A"
    case simple = "B"

    var title: String {
        switch self {
        case .keepsake: tr("A · Keepsake", "A · الذكريات")
        case .simple: tr("B · Simple", "B · البسيط")
        }
    }
}

enum PaywallExperiment {
    private static let key = "paywall.variant"
    private static let forcedKey = "paywall.forced"

    static var variant: PaywallVariant {
        let d = UserDefaults.standard
        if let forced = d.string(forKey: forcedKey).flatMap(PaywallVariant.init(rawValue:)) { return forced }
        if let saved = d.string(forKey: key).flatMap(PaywallVariant.init(rawValue:)) { return saved }
        let picked: PaywallVariant = Bool.random() ? .keepsake : .simple
        d.set(picked.rawValue, forKey: key)
        return picked
    }

    /// TestFlight / sandbox only: lets testers see either paywall.
    static var forced: PaywallVariant? {
        get { UserDefaults.standard.string(forKey: forcedKey).flatMap(PaywallVariant.init(rawValue:)) }
        set { UserDefaults.standard.set(newValue?.rawValue, forKey: forcedKey) }
    }

    static var isTestBuild: Bool { Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt" }

    static func recordShown(_ shown: PaywallVariant, reason: String) {
        Purchases.shared.attribution.setAttributes([
            "paywall_variant": shown.rawValue,
            "paywall_last_reason": reason,
        ])
    }

    static func recordPurchase(_ shown: PaywallVariant, product: String) {
        Purchases.shared.attribution.setAttributes([
            "paywall_converted": shown.rawValue,
            "paywall_product": product,
        ])
    }
}

/// RevenueCat-backed purchases. Existing product IDs and the "premium" entitlement are kept,
/// so everyone who already bought BabyMeter keeps their access.
///
/// Plus is on when RevenueCat grants it, or when Apple itself lists an active Plus purchase on this
/// Apple ID. The second check is what makes redeemed codes count: Apple records them on the device,
/// even when RevenueCat hasn't heard about them or doesn't link that product to the entitlement.
@MainActor
@Observable
final class PlusStore: NSObject, PurchasesDelegate {
    static let shared = PlusStore()

    private(set) var isPremium = UserDefaults.standard.bool(forKey: "cachedPremium")
    private(set) var packages: [PlanKind: Package] = [:]
    /// The lower-priced yearly plan used by paywall B. Bought directly from StoreKit through RevenueCat.
    private(set) var liteProduct: StoreProduct?
    static let liteProductID = "premium_annual_lite"
    private(set) var trialEligible: [PlanKind: Bool] = [:]
    private(set) var isTrialActive = false
    private(set) var activeProductID: String?
    private(set) var expirationDate: Date?
    private(set) var isLoading = false
    private(set) var isPurchasing = false
    var errorMessage: String?

    private var started = false
    private var appleUpdates: Task<Void, Never>?

    func start() async {
        if !started {
            started = true
            Purchases.shared.delegate = self
            // Codes redeemed while the app is open, approved Ask to Buy requests and refunds arrive here.
            // It sleeps until Apple sends something. RevenueCat finishes the transactions.
            appleUpdates = Task { [weak self] in
                for await _ in StoreKit.Transaction.updates {
                    await self?.readApplePurchases()
                    await self?.tellRevenueCat()
                }
            }
        }
        await refresh()
        await loadOfferings()
    }

    func refresh() async {
        await readApplePurchases()
        if let info = try? await Purchases.shared.customerInfo() { apply(info) }
        await tellRevenueCat()
    }

    /// After Apple's code sheet closes. If the purchase lands a moment later, `appleUpdates` picks it up.
    func codeSheetClosed() async {
        await refresh()
        if !isPremium, let info = try? await Purchases.shared.syncPurchases() { apply(info) }
    }

    func loadOfferings() async {
        isLoading = true
        defer { isLoading = false }
        do {
            guard let offering = try await Purchases.shared.offerings().current else { return }
            var found: [PlanKind: Package] = [:]
            for package in offering.availablePackages {
                let id = package.storeProduct.productIdentifier
                switch package.packageType {
                case .annual: found[.annual] = package
                case .monthly: found[.monthly] = package
                case .lifetime: found[.lifetime] = package
                default:
                    if let plan = PlanKind.allCases.first(where: { $0.productID == id }) { found[plan] = package }
                }
            }
            packages = found
            if liteProduct == nil {
                liteProduct = await Purchases.shared.products([PlusStore.liteProductID]).first
            }
            let ids = [PlanKind.annual, .monthly].compactMap { found[$0]?.storeProduct.productIdentifier }
            if !ids.isEmpty {
                let result = await Purchases.shared.checkTrialOrIntroDiscountEligibility(productIdentifiers: ids)
                for plan in [PlanKind.annual, .monthly] {
                    guard let id = found[plan]?.storeProduct.productIdentifier,
                          let product = found[plan]?.storeProduct else { continue }
                    trialEligible[plan] = result[id]?.status == .eligible && product.introductoryDiscount != nil
                }
            }
        } catch {
            errorMessage = tr("The App Store isn't reachable right now. Please try again in a moment.",
                              "متجر التطبيقات غير متاح الآن. حاول مرة أخرى بعد قليل.")
        }
    }

    func purchase(_ plan: PlanKind) async -> Bool {
        guard let package = packages[plan] else {
            errorMessage = tr("This plan isn't available right now.", "هذه الخطة غير متاحة الآن.")
            return false
        }
        isPurchasing = true
        errorMessage = nil
        defer { isPurchasing = false }
        do {
            let result = try await Purchases.shared.purchase(package: package)
            if result.userCancelled { return false }
            apply(result.customerInfo)
            if isTrialActive, let end = expirationDate {
                await Reminders.scheduleTrialReminder(trialEnds: end)
            }
            return isPremium
        } catch {
            errorMessage = tr("The purchase didn't go through. Nothing was charged.", "لم تكتمل عملية الشراء. لم يتم خصم أي مبلغ.")
            return false
        }
    }

    /// Buys the lower-priced yearly plan (paywall B).
    func purchaseLite() async -> Bool {
        guard let product = liteProduct else {
            errorMessage = tr("This plan isn't available right now.", "هذه الخطة غير متاحة الآن.")
            return false
        }
        isPurchasing = true
        errorMessage = nil
        defer { isPurchasing = false }
        do {
            let result = try await Purchases.shared.purchase(product: product)
            if result.userCancelled { return false }
            apply(result.customerInfo)
            return isPremium
        } catch {
            errorMessage = tr("The purchase didn't go through. Nothing was charged.", "لم تكتمل عملية الشراء. لم يتم خصم أي مبلغ.")
            return false
        }
    }

    var litePerMonth: String? {
        guard let product = liteProduct else { return ScreenshotMode.isActive ? "$0.83" : nil }
        let monthly = (product.price as NSDecimalNumber).doubleValue / 12
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = product.priceFormatter?.locale ?? .current
        return formatter.string(from: NSNumber(value: monthly))
    }

    func restore() async -> Bool {
        isPurchasing = true
        errorMessage = nil
        defer { isPurchasing = false }
        await readApplePurchases()
        do {
            apply(try await Purchases.shared.restorePurchases())
            if !isPremium {
                // Ask the App Store for this Apple ID's full history (it may ask to sign in).
                try? await AppStore.sync()
                await refresh()
            }
            if !isPremium { errorMessage = tr("No previous purchase was found for this Apple ID.", "لم يتم العثور على مشتريات سابقة لهذا الحساب.") }
            return isPremium
        } catch {
            if isPremium { return true }
            errorMessage = tr("Restore failed. Please try again.", "فشلت الاستعادة. حاول مرة أخرى.")
            return false
        }
    }

    nonisolated func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        Task { @MainActor in self.apply(customerInfo) }
    }

    // MARK: Who has Plus

    /// Every product that unlocks Plus, best first.
    private static let plusProductIDs = [PlanKind.lifetime.productID, PlanKind.annual.productID, liteProductID, PlanKind.monthly.productID]

    private static let revenueCatKey = "cachedRevenueCatPlus", appleKey = "cachedApplePlus"
    /// RevenueCat's last answer. Installs from before 2.2.1 only have the overall answer, which was RevenueCat's.
    private var revenueCatPlus = UserDefaults.standard.object(forKey: PlusStore.revenueCatKey) as? Bool
        ?? UserDefaults.standard.bool(forKey: "cachedPremium")
    private var revenueCatProductID: String?
    /// The active Plus product Apple lists for this Apple ID, if any.
    private var appleProductID = UserDefaults.standard.string(forKey: PlusStore.appleKey)
    private var appleTransactionID: UInt64?
    private var toldRevenueCat: Set<UInt64> = []

    private func apply(_ info: CustomerInfo) {
        let entitlement = info.entitlements[AppConfig.entitlementID]
        let entitled = entitlement?.isActive == true
        // The lite plan also unlocks Plus, even before it's attached to the entitlement in RevenueCat.
        let hasLite = info.activeSubscriptions.contains(PlusStore.liteProductID)
        revenueCatPlus = entitled || hasLite
        revenueCatProductID = entitled ? entitlement?.productIdentifier : (hasLite ? PlusStore.liteProductID : nil)
        expirationDate = entitlement?.expirationDate
        isTrialActive = entitled && entitlement?.periodType == .trial
        updatePlus()
    }

    /// Reads Apple's own verified, on-device record. Works offline, and also notices refunds and expiry.
    private func readApplePurchases() async {
        var active: [String: UInt64] = [:]
        for await result in StoreKit.Transaction.currentEntitlements {
            if let t = Self.activePlus(result) { active[t.productID] = t.id }
        }
        if active.isEmpty {
            for id in Self.plusProductIDs {
                if let latest = await StoreKit.Transaction.latest(for: id), let t = Self.activePlus(latest) { active[t.productID] = t.id }
            }
        }
        appleProductID = Self.plusProductIDs.first { active[$0] != nil }
        appleTransactionID = appleProductID.flatMap { active[$0] }
        updatePlus()
    }

    private static func activePlus(_ result: StoreKit.VerificationResult<StoreKit.Transaction>) -> StoreKit.Transaction? {
        guard case .verified(let t) = result, plusProductIDs.contains(t.productID),
              t.revocationDate == nil, !t.isUpgraded else { return nil }
        if let expires = t.expirationDate, expires <= .now { return nil }
        return t
    }

    /// Apple has a purchase RevenueCat doesn't count yet: send it over, once per purchase and launch.
    private func tellRevenueCat() async {
        guard let id = appleTransactionID, !revenueCatPlus, toldRevenueCat.insert(id).inserted else { return }
        if let info = try? await Purchases.shared.syncPurchases() { apply(info) } else { toldRevenueCat.remove(id) }
    }

    private func updatePlus() {
        let lifetime = PlanKind.lifetime.productID
        let plus = revenueCatPlus || appleProductID != nil
        activeProductID = appleProductID == lifetime ? lifetime : (revenueCatProductID ?? appleProductID)
        if isPremium != plus { isPremium = plus }
        let defaults = UserDefaults.standard
        defaults.set(plus, forKey: "cachedPremium")
        defaults.set(revenueCatPlus, forKey: Self.revenueCatKey)
        defaults.set(appleProductID, forKey: Self.appleKey)
    }

    // MARK: Display helpers

    func price(_ plan: PlanKind) -> String? { packages[plan]?.storeProduct.localizedPriceString ?? ScreenshotMode.price(plan) }

    /// Whether a plan can be shown (real package, or sample in screenshot mode).
    func hasPlan(_ plan: PlanKind) -> Bool { packages[plan] != nil || ScreenshotMode.price(plan) != nil }

    var litePrice: String? { liteProduct?.localizedPriceString ?? (ScreenshotMode.isActive ? "$9.99" : nil) }

    /// "3.33 / month" for the yearly plan.
    var annualPerMonth: String? {
        guard let product = packages[.annual]?.storeProduct else { return ScreenshotMode.isActive ? "$1.67" : nil }
        let monthly = (product.price as NSDecimalNumber).doubleValue / 12
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = product.priceFormatter?.locale ?? .current
        return formatter.string(from: NSNumber(value: monthly))
    }

    /// Percentage saved by paying yearly instead of monthly.
    var annualSavings: Int? {
        guard let annual = packages[.annual]?.storeProduct.price,
              let monthly = packages[.monthly]?.storeProduct.price else { return ScreenshotMode.isActive ? 44 : nil }
        let a = (annual as NSDecimalNumber).doubleValue, m = (monthly as NSDecimalNumber).doubleValue * 12
        guard m > 0, a < m else { return nil }
        return Int(((1 - a / m) * 100).rounded())
    }

    func trialDays(_ plan: PlanKind) -> Int? {
        if ScreenshotMode.isActive && packages.isEmpty { return plan == .annual ? 7 : nil }
        guard trialEligible[plan] == true,
              let discount = packages[plan]?.storeProduct.introductoryDiscount,
              discount.paymentMode == .freeTrial else { return nil }
        let period = discount.subscriptionPeriod
        switch period.unit {
        case .day: return period.value
        case .week: return period.value * 7
        case .month: return period.value * 30
        case .year: return period.value * 365
        @unknown default: return nil
        }
    }

    var planDescription: String {
        guard isPremium else { return tr("Free", "مجاني") }
        if activeProductID == PlanKind.lifetime.productID { return tr("Plus · Lifetime", "بلس · مدى الحياة") }
        if isTrialActive { return tr("Plus · Free trial", "بلس · تجربة مجانية") }
        if activeProductID == PlanKind.monthly.productID { return tr("Plus · Monthly", "بلس · شهري") }
        if activeProductID == PlusStore.liteProductID { return tr("Plus · Yearly", "بلس · سنوي") }
        return tr("Plus · Yearly", "بلس · سنوي")
    }

    func openManageSubscriptions() {
        if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
            UIApplication.shared.open(url)
        }
    }
}
