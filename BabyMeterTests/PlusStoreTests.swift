import StoreKit
import StoreKitTest
import XCTest
@testable import BabyMeterBabyGrowthAndMilestoneTracker

/// Purchases that Apple records outside the app's own buy button (a redeemed code looks exactly like
/// this) must unlock Plus, and refunds or expiry must lock it again.
@MainActor
final class PlusStoreTests: XCTestCase {
    private var session: SKTestSession!
    private var store: PlusStore { PlusStore.shared }

    override func setUp() async throws {
        L10n.code = "en"
        session = try SKTestSession(configurationFileNamed: "TestProducts")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        await store.start()
        try await settle(false)
    }

    override func tearDown() async throws { session.clearTransactions() }

    /// A purchase the app didn't start: straight from Apple's test store, not through RevenueCat.
    /// Left unfinished, like a redeemed code when it arrives.
    @discardableResult
    private func buyOutsideTheApp(_ id: String) async throws -> UInt64 {
        do { return try await session.buyProduct(identifier: id).id }
        catch { print("PLUS test store:", error) }
        let found = try await Product.products(for: [id])
        print("PLUS products:", found.map(\.id))
        let result = try await XCTUnwrap(found.first).purchase()
        guard case .success(.verified(let t)) = result else { throw XCTSkip("The test store didn't sell \(id): \(result)") }
        return t.id
    }

    /// Waits without calling `refresh`: the app has to notice by itself.
    private func waitForPlus(_ expected: Bool, seconds: Int = 20) async throws {
        for _ in 0..<(seconds * 5) where store.isPremium != expected { try await Task.sleep(for: .milliseconds(200)) }
        XCTAssertEqual(store.isPremium, expected)
    }

    /// Like coming back to the app.
    private func settle(_ expected: Bool) async throws {
        for _ in 0..<20 {
            await store.refresh()
            if store.isPremium == expected { break }
            try await Task.sleep(for: .milliseconds(500))
        }
        XCTAssertEqual(store.isPremium, expected)
    }

    func testFreeWithoutPurchases() async throws {
        XCTAssertFalse(store.isPremium)
        XCTAssertEqual(store.planDescription, "Free")
    }

    func testLifetimeFromOutsideUnlocksByItselfAndRefundLocks() async throws {
        let bought = try await buyOutsideTheApp("lifetime")
        try await waitForPlus(true)
        XCTAssertEqual(store.planDescription, "Plus · Lifetime")
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "cachedPremium"))
        print("PLUS lifetime:", store.planDescription)

        try session.refundTransaction(identifier: UInt(bought))
        try await settle(false)
        XCTAssertEqual(store.planDescription, "Free")
        print("PLUS after refund:", store.planDescription)
    }

    func testYearlyFromOutsideUnlocksAndExpiryLocks() async throws {
        try await buyOutsideTheApp("premium_annual")
        try await waitForPlus(true)
        XCTAssertEqual(store.planDescription, "Plus · Yearly")
        print("PLUS yearly:", store.planDescription)

        try session.expireSubscription(productIdentifier: "premium_annual")
        try await settle(false)
        print("PLUS after expiry:", store.planDescription)
    }

    /// The code was redeemed in the App Store before this version: opening the app is enough.
    func testReturningToTheAppUnlocks() async throws {
        try await buyOutsideTheApp("lifetime")
        await store.refresh()
        try await settle(true)
        XCTAssertEqual(store.activeProductID, "lifetime")
    }
}
