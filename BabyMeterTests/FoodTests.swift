import XCTest
@testable import BabyMeterBabyGrowthAndMilestoneTracker

@MainActor
final class FoodTests: XCTestCase {
    private var baby: Baby!

    override func setUp() async throws {
        L10n.code = "en"
        baby = Persistence.shared.newBaby()
        baby.name = "Foods"
        baby.birthDate = Calendar.current.date(byAdding: .day, value: -215, to: .now)
        Persistence.shared.save()
    }

    override func tearDown() async throws { Persistence.shared.delete(baby) }

    @discardableResult
    private func taste(_ id: String, daysAgo: Double, _ liking: Liking = .loved) throws -> CareLog {
        FoodLog.add(try XCTUnwrap(FoodCatalog.food(id)), liking, at: .now.addingTimeInterval(-daysAgo * 86_400), to: baby, by: "Test")
    }

    func testCatalogIsCompleteAndSafe() {
        XCTAssertEqual(Set(FoodCatalog.all.map(\.id)).count, FoodCatalog.all.count)
        for a in Allergen.allCases { XCTAssertTrue(FoodCatalog.all.contains { $0.allergen == a }, a.rawValue) }
        for f in FoodCatalog.all {
            for t in [f.name, f.first, f.later] + (f.care.map { [$0] } ?? []) {
                XCTAssertFalse(t.en.isEmpty); XCTAssertFalse(t.ar.isEmpty)
            }
            XCTAssertFalse(f.name.en.lowercased().contains("honey"), "Honey is never a suggestion")
        }
        // The classic choking foods always carry a warning.
        for id in ["grapes", "carrot", "apple", "peanut", "almond", "cheese", "corn", "beans", "berries", "beef", "tomato"] {
            XCTAssertNotNil(FoodCatalog.food(id)?.care, id)
        }
    }

    func testTastesStayOutOfOtherLogs() throws {
        try taste("lentils", daysAgo: 1)
        XCTAssertEqual(baby.foodList.count, 1)
        XCTAssertTrue(baby.logList.isEmpty)
        XCTAssertTrue(baby.healthList.isEmpty)
        XCTAssertFalse(baby.isSickDay)
    }

    func testNewFoodIsWatchedForThreeDays() throws {
        try taste("lentils", daysAgo: 1)
        XCTAssertEqual(baby.foodDiary.watching()?.day, 2)
        try taste("lentils", daysAgo: 0)
        XCTAssertEqual(baby.foodDiary.watching()?.day, 2, "A repeat doesn't restart the count")
        XCTAssertNil(baby.foodDiary.watching(now: .now.addingTimeInterval(3 * 86_400)))
    }

    func testReactionStopsNewAllergens() throws {
        for (i, id) in ["oats", "lentils", "banana"].enumerated() { try taste(id, daysAgo: Double(20 - i * 4)) }
        XCTAssertTrue(baby.foodDiary.ideas(askDoctorFirst: false, limit: 3).contains { $0.allergen != nil })
        XCTAssertLessThanOrEqual(baby.foodDiary.ideas(askDoctorFirst: false, limit: 3).filter { $0.allergen != nil }.count, 1)
        XCTAssertFalse(baby.foodDiary.ideas(askDoctorFirst: true, limit: 40).contains { [.peanut, .egg, .treeNut].contains($0.allergen) })
        let egg = try taste("egg", daysAgo: 1)
        FoodLog.set([.hives], on: egg, of: baby)
        let diary = baby.foodDiary
        XCTAssertEqual(diary.status(.egg), .reacted)
        XCTAssertNil(diary.watching())
        XCTAssertFalse(diary.ideas(askDoctorFirst: false, limit: 40).contains { $0.allergen != nil })
        XCTAssertEqual(egg.foodID, "egg")
        FoodLog.set([], on: egg, of: baby)
        XCTAssertEqual(baby.foodDiary.status(.egg), .started)
    }

    func testReactionAdviceLeansSafe() {
        XCTAssertEqual(ReactionAdvice.level([]), .none)
        XCTAssertEqual(ReactionAdvice.level([.rash]), .doctor)
        XCTAssertEqual(ReactionAdvice.level([.breathing]), .emergency)
        XCTAssertEqual(ReactionAdvice.level([.swelling]), .emergency)
        XCTAssertEqual(ReactionAdvice.level([.hives, .vomiting]), .emergency)
    }

    func testFreePlanNeverBlocksAllergens() throws {
        for (i, f) in FoodCatalog.all.filter({ $0.allergen == nil }).prefix(FoodLog.freeFoods).enumerated() { try taste(f.id, daysAgo: Double(60 - i)) }
        let diary = baby.foodDiary
        let more = try XCTUnwrap(FoodCatalog.all.first { $0.allergen == nil && diary.tried[$0.id] == nil })
        XCTAssertTrue(FoodLog.needsPlus(more, diary: diary, isPremium: false))
        XCTAssertFalse(FoodLog.needsPlus(more, diary: diary, isPremium: true))
        XCTAssertFalse(FoodLog.needsPlus(try XCTUnwrap(FoodCatalog.food("peanut")), diary: diary, isPremium: false))
        XCTAssertFalse(FoodLog.needsPlus(try XCTUnwrap(FoodCatalog.food(diary.list[0].id)), diary: diary, isPremium: false), "A known food can always be saved again")
    }

    func testOwnFood() throws {
        let f = try XCTUnwrap(FoodCatalog.food("own:Maqluba"))
        XCTAssertEqual(f.name.text, "Maqluba")
        try taste(f.id, daysAgo: 0)
        XCTAssertEqual(baby.foodDiary.tried.count, 1)
    }

    /// A baby born 10 weeks early must be read at the corrected age.
    func testGrowthUsesCorrectedAge() throws {
        let birth = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -183, to: .now))
        baby.birthDate = birth
        let term = try XCTUnwrap(baby.percentile(6.0, .weight, on: .now))
        baby.gestationalWeeks = 30
        let early = try XCTUnwrap(baby.percentile(6.0, .weight, on: .now))
        XCTAssertGreaterThan(early, term + 10)
        XCTAssertNil(baby.percentile(2.0, .weight, on: birth.addingTimeInterval(20 * 86_400)), "Not before the due date")
        print("PLUS growth term", term, "early", early)
        XCTAssertEqual(BabyAge(birthDate: birth.addingTimeInterval(-800 * 86_400), gestationalWeeks: 30).growthMonths ?? 0,
                       BabyAge(birthDate: birth.addingTimeInterval(-800 * 86_400)).monthsDecimal, accuracy: 0.01)
    }
}
