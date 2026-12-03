import XCTest
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class TodayAskCoreLoopTests: XCTestCase {
    func testDailyActivityIsDeterministicAndAgeRelevant() {
        let provider = LocalActivityProvider()
        let id = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let first = provider.activity(for: id, ageMonths: 8, on: date)
        let second = provider.activity(for: id, ageMonths: 8, on: date)
        XCTAssertEqual(first?.id, second?.id)
        XCTAssertEqual(first?.ageBand, .sitter)
    }

    func testGuidanceRequiresAgeContext() async throws {
        let context = BabyGuidanceContext(ageMonths: 8, includedCategories: [.recentMilestones])
        let result = try await LocalGuidanceProvider().guidance(for: "Should my baby be crawling?", context: context)
        XCTAssertEqual(result.kind, .missingContext)
        XCTAssertNil(result.source)
    }

    func testUnsupportedGuidanceDoesNotClaimSource() async throws {
        let context = BabyGuidanceContext(ageMonths: 8, includedCategories: [.age])
        let result = try await LocalGuidanceProvider().guidance(for: "What color should the nursery be?", context: context)
        XCTAssertEqual(result.kind, .unsupported)
        XCTAssertNil(result.source)
    }

    func testUrgentQuestionDirectsToEmergencyHelpWithoutCitation() async throws {
        let context = BabyGuidanceContext(ageMonths: 8, includedCategories: [.age])
        let result = try await LocalGuidanceProvider().guidance(for: "My baby cannot breathe", context: context)
        XCTAssertEqual(result.kind, .urgent)
        XCTAssertTrue(result.shortAnswer.contains("emergency services"))
        XCTAssertNil(result.source)
    }

    func testSupportedAnswerHasStructuredEducationalSections() async throws {
        let context = BabyGuidanceContext(ageMonths: 8, includedCategories: [.age, .recentMilestones])
        let result = try await LocalGuidanceProvider().guidance(for: "Should my baby be crawling?", context: context)
        XCTAssertEqual(result.kind, .answer)
        XCTAssertFalse(result.shortAnswer.isEmpty)
        XCTAssertNotNil(result.whyItMayFit)
        XCTAssertNotNil(result.whatToNotice)
        XCTAssertNotNil(result.whatToTry)
    }

    func testContextContainsNoIdentityOrPrivateTextFields() {
        let context = BabyGuidanceContext(ageMonths: 8, recentMilestoneIDs: ["gm_6"], includedCategories: [.age])
        let labels = Set(Mirror(reflecting: context).children.compactMap(\.label))
        XCTAssertFalse(labels.contains("name"))
        XCTAssertFalse(labels.contains("dateOfBirth"))
        XCTAssertFalse(labels.contains("notes"))
        XCTAssertFalse(labels.contains("question"))
    }

    func testAnalyticsAllowlistMatchesPrivacySafeCoreEvents() {
        let expected: Set<String> = [
            "today_viewed", "ask_started", "ask_submitted", "guidance_received",
            "guidance_saved_to_timeline", "activity_opened_from_today",
            "moment_started_from_today", "first_session_activation_completed"
        ]
        XCTAssertEqual(AnalyticsEvent.allowed, expected)
    }
}
