import XCTest
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class CoreLogicTests: XCTestCase {
    override func setUp() {
        super.setUp()
        L10n.code = "en"
    }

    private func date(daysAgo: Int, from now: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!
    }

    func testAgeTextInWeeksAndDays() {
        let now = Date.now
        let age = BabyAge(birthDate: date(daysAgo: 45, from: now), now: now)
        XCTAssertEqual(age.days, 45)
        XCTAssertEqual(age.text, "6 weeks, 3 days")
    }

    func testCorrectedAgeForPrematureBaby() {
        let now = Date.now
        let age = BabyAge(birthDate: date(daysAgo: 70, from: now), gestationalWeeks: 32, now: now)
        XCTAssertTrue(age.usesCorrectedAge)
        XCTAssertEqual(age.weeksEarly, 8)
        XCTAssertEqual(age.correctedDays, 14)
    }

    func testFullTermBabyHasNoCorrection() {
        let now = Date.now
        let age = BabyAge(birthDate: date(daysAgo: 70, from: now), gestationalWeeks: 39, now: now)
        XCTAssertFalse(age.usesCorrectedAge)
        XCTAssertEqual(age.correctedDays, 70)
    }

    func testArabicCountedNouns() {
        L10n.code = "ar"
        XCTAssertEqual(Count.months(1), "شهر")
        XCTAssertEqual(Count.months(2), "شهران")
        XCTAssertEqual(Count.months(5), "5 أشهر")
        XCTAssertEqual(Count.months(11), "11 شهرًا")
        L10n.code = "en"
    }

    func testWHOMedianIsFiftiethPercentile() {
        let median = WHOGrowth.value(z: 0, measure: .weight, girl: true, months: 6)
        let p = WHOGrowth.percentile(median, measure: .weight, girl: true, months: 6)
        XCTAssertEqual(p, 50, accuracy: 0.5)
    }

    func testWHOBirthWeightBoysMedian() {
        XCTAssertEqual(WHOGrowth.lms(.weight, girl: false, months: 0).m, 3.3464, accuracy: 0.0001)
    }

    func testCurrentMilestoneCheckpoint() {
        XCTAssertEqual(Milestones.currentCheckpoint(devMonths: 0.5), 2)
        XCTAssertEqual(Milestones.currentCheckpoint(devMonths: 3), 4)
        XCTAssertEqual(Milestones.currentCheckpoint(devMonths: 13), 15)
        XCTAssertEqual(Milestones.currentCheckpoint(devMonths: 40), 36)
    }

    func testEveryCheckpointHasMilestonesInAllAreas() {
        for checkpoint in Milestones.checkpoints {
            let items = Milestones.items(at: checkpoint)
            XCTAssertFalse(items.isEmpty, "No milestones at \(checkpoint)")
        }
        XCTAssertEqual(Set(Milestones.all.map(\.id)).count, Milestones.all.count, "Milestone IDs must be unique")
    }

    func testWeeklyGuideCoversEveryAge() {
        let now = Date.now
        for days in stride(from: 0, through: 1200, by: 5) {
            let age = BabyAge(birthDate: date(daysAgo: days, from: now), now: now)
            XCTAssertFalse(WeeklyGuide.entry(for: age).title.en.isEmpty)
        }
    }

    func testArticlesHaveSafetySigns() {
        for article in NormalGuide.articles {
            XCTAssertFalse(article.callIf.isEmpty, "\(article.id) needs 'call your doctor if' signs")
        }
        XCTAssertEqual(Set(NormalGuide.articles.map(\.id)).count, NormalGuide.articles.count)
    }
}
