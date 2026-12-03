import XCTest
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class ContextRetentionFoundationTests: XCTestCase {
    func testGrowthStoryRangeUsesBirthForFirstYear() {
        let birth = Date(timeIntervalSince1970: 1_700_000_000)
        let inside = GrowthStoryItem(id: "in", date: birth.addingTimeInterval(300 * 86_400), kind: .memory, title: "Inside", detail: nil, memory: nil, photoFilename: nil, legacyPhotoData: Data())
        let outside = GrowthStoryItem(id: "out", date: birth.addingTimeInterval(400 * 86_400), kind: .memory, title: "Outside", detail: nil, memory: nil, photoFilename: nil, legacyPhotoData: Data())
        XCTAssertEqual(GrowthStoryRangeService.items([inside, outside], range: .firstYear, birthDate: birth).map(\.id), ["in"])
    }

    func testExportContainsOnlySuppliedItems() {
        let item = GrowthStoryItem(id: "one", date: .now, kind: .milestone, title: "A real milestone", detail: nil, memory: nil, photoFilename: nil, legacyPhotoData: Data())
        let text = GrowthStoryRangeService.exportText(babyName: "Maya", items: [item], range: .all)
        XCTAssertTrue(text.contains("Maya’s Growth Story"))
        XCTAssertTrue(text.contains("A real milestone"))
    }

    func testRetentionForeverHasNoCutoff() {
        XCTAssertNil(LocalRetentionService.cutoff(for: .forever))
        XCTAssertNotNil(LocalRetentionService.cutoff(for: .sixMonths))
    }
}
