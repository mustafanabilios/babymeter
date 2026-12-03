import XCTest
import SwiftData
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class ActivitiesTests: XCTestCase {
    func testAgeBandsCoverBoundaries() { XCTAssertEqual(AgeBand.band(for: 0), .newborn); XCTAssertEqual(AgeBand.band(for: 3), .early); XCTAssertEqual(AgeBand.band(for: 24), .two); XCTAssertEqual(AgeBand.band(for: 72), .preschool) }
    func testCatalogCoverageAndValidMilestones() { for band in AgeBand.allCases { XCTAssertEqual(ActivityCatalog.activities(band: band).count, 4) }; XCTAssertTrue(ActivityCatalog.all.allSatisfy { $0.relatedMilestoneIDs.allSatisfy { MilestoneSeedData.milestone(for: $0) != nil } }) }
    func testFiltering() { XCTAssertTrue(ActivityCatalog.activities(band: AgeBand.newborn, domain: DevelopmentalDomain.movement).allSatisfy { $0.ageBand == .newborn && $0.domains.contains(.movement) }) }
    func testRecommendationIsDeterministic() { let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!; let date = Date(timeIntervalSince1970: 1_700_000_000); XCTAssertEqual(ActivityCatalog.daily(for: id, on: date, from: ActivityCatalog.all), ActivityCatalog.daily(for: id, on: date, from: ActivityCatalog.all)) }
    @MainActor func testSavedTriedArePerBabyAndMilestonesIsolated() throws { let container = try ModelContainer(for: Baby.self, ActivityRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true)); let context = container.mainContext; let one = UUID(), two = UUID(); try ActivityStore.setSaved(true, activityID: "n-face", babyID: one, in: context); try ActivityStore.setTried(true, activityID: "n-face", babyID: one, in: context); XCTAssertTrue(try ActivityStore.record(activityID: "n-face", babyID: one, in: context).isSaved); XCTAssertFalse(try ActivityStore.record(activityID: "n-face", babyID: two, in: context).isSaved); XCTAssertEqual(try context.fetch(FetchDescriptor<MilestoneEvent>()).count, 0) }
}
