import XCTest
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class PremiumStoreTests: XCTestCase {
    func testProductIdentifiersRemainExistingValues() {
        XCTAssertEqual(ProductID.monthly, "premium_monthly")
        XCTAssertEqual(ProductID.annual, "premium_annual")
        XCTAssertEqual(ProductID.lifetime, "lifetime")
        XCTAssertEqual(EntitlementID.premium, "premium")
    }

    func testEligibleMonthlyAndAnnualPromiseAppleTrial() {
        XCTAssertEqual(PaywallModel.cta(plan: .monthly, eligibility: .eligible, price: "$2.99"), "Start 3-Day Free Trial")
        XCTAssertTrue(PaywallModel.detail(for: .annual, eligibility: .eligible, price: "$19.99").contains("3 days free"))
    }

    func testUnknownEligibilityNeverPromisesTrial() {
        let detail = PaywallModel.detail(for: .monthly, eligibility: .loading, price: "$2.99")
        XCTAssertFalse(detail.contains("3 days free"))
        XCTAssertTrue(detail.contains("Checking"))
    }

    func testMonthlyAlwaysExplainsConfiguredTrialWithoutPromisingEligibility() {
        let detail = PaywallModel.detail(for: .monthly, eligibility: .ineligible, price: "$2.99")
        XCTAssertTrue(detail.contains("3 days free for eligible subscribers"))
        XCTAssertFalse(detail.contains("Charged today"))
        XCTAssertEqual(PaywallModel.cta(plan: .annual, eligibility: .ineligible, price: "$19.99"), "Subscribe Annually")
    }

    func testLifetimeHasNoTrialOrRenewalCopy() {
        let detail = PaywallModel.detail(for: .lifetime, eligibility: .eligible, price: "$9.99")
        XCTAssertFalse(detail.localizedCaseInsensitiveContains("trial"))
        XCTAssertTrue(detail.contains("No renewal"))
        XCTAssertEqual(PaywallModel.cta(plan: .lifetime, eligibility: .eligible, price: "$9.99"), "Get Lifetime Access for $9.99")
    }

    func testPackageResolverPreservesOfferingMapping() {
        XCTAssertEqual(PackageResolver.plan(packageIdentifier: "$rc_lifetime", productIdentifier: "other"), .lifetime)
        XCTAssertEqual(PackageResolver.plan(packageIdentifier: "$rc_monthly", productIdentifier: "other"), .monthly)
        XCTAssertEqual(PackageResolver.plan(packageIdentifier: "$rc_annual", productIdentifier: "other"), .annual)
        XCTAssertEqual(PackageResolver.plan(packageIdentifier: "custom", productIdentifier: ProductID.lifetime), .lifetime)
        XCTAssertNil(PackageResolver.plan(packageIdentifier: "missing", productIdentifier: "missing"))
    }

    func testAllowedAnalyticsContainNoPrivatePayloadFields() {
        XCTAssertTrue(BillingEventRecorder.isAllowed("paywall_shown_after_onboarding"))
        XCTAssertTrue(BillingEventRecorder.isAllowed("entitlement_confirmed"))
        XCTAssertFalse(BillingEventRecorder.isAllowed("baby_name"))
    }
}
