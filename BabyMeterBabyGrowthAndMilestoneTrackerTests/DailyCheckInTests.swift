import XCTest
import SwiftData
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class DailyCheckInTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
    private func baby(_ name: String = "Mia") -> Baby { Baby(name: name, sex: "female", dateOfBirth: Date(timeIntervalSince1970: 1_700_000_000)) }
    @MainActor private func container() throws -> ModelContainer {
        try ModelContainer(for: Baby.self, GrowthLog.self, MilestoneEvent.self, TeethingRecord.self,
                           NurseChatMessage.self, GrowthStorySnapshot.self, PhotoMemory.self, DailyCheckIn.self,
                           ActivityRecord.self, DiaryEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    func testMomentProductRulesAndOptionalDefaults() {
        XCTAssertEqual(CheckInMoment.allCases.map(\.rawValue), ["smile", "newSound", "movement", "play", "cuddle", "firsts", "everyday"])
        let b = baby(); let item = DailyCheckIn(baby: b, localDay: .now, prompt: "Prompt")
        XCTAssertEqual(item.note, ""); XCTAssertTrue(item.momentTypes.isEmpty); XCTAssertNil(item.photoFilename); XCTAssertNil(item.linkedMemoryID)
    }

    func testPromptIsDeterministicAgeAwareAndChangesByDay() {
        let id = UUID(); let birth = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1))!
        let d1 = calendar.date(from: DateComponents(year: 2025, month: 2, day: 1))!, d2 = calendar.date(byAdding: .day, value: 1, to: d1)!
        XCTAssertEqual(DailyCheckInPromptProvider.prompt(babyID: id, date: d1, birthDate: birth, calendar: calendar), DailyCheckInPromptProvider.prompt(babyID: id, date: d1, birthDate: birth, calendar: calendar))
        XCTAssertNotEqual(DailyCheckInPromptProvider.prompt(babyID: id, date: d1, birthDate: birth, calendar: calendar).id, DailyCheckInPromptProvider.prompt(babyID: id, date: d2, birthDate: birth, calendar: calendar).id)
    }

    @MainActor func testUniquenessUpsertEditAndSavedPromptStability() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let date = Date(timeIntervalSince1970: 1_740_000_000)
        let first = try DailyCheckInStore.upsert(in: context, baby: b, date: date, prompt: .init(id: "one", text: "One"), note: " first ", moments: ["smile"])
        let second = try DailyCheckInStore.upsert(in: context, baby: b, date: date.addingTimeInterval(100), prompt: .init(id: "two", text: "Two"), note: "edited", moments: ["play"])
        XCTAssertEqual(first.id, second.id); XCTAssertEqual(second.promptID, "one"); XCTAssertEqual(second.prompt, "One"); XCTAssertEqual(second.note, "edited")
        XCTAssertEqual(try context.fetch(FetchDescriptor<DailyCheckIn>()).count, 1)
    }

    func testUnlimitedHistoryScopingAndSorting() {
        let a = baby(), b = baby("Noah")
        let many = (0..<251).map { DailyCheckIn(baby: a, localDay: Date(timeIntervalSince1970: Double($0)), prompt: "P", createdAt: Date(timeIntervalSince1970: Double($0))) }
        let other = DailyCheckIn(baby: b, localDay: .now, prompt: "Other")
        let result = DailyCheckInStore.scoped(many + [other], babyID: a.id)
        XCTAssertEqual(result.count, 251); XCTAssertEqual(result.first?.localDay, Date(timeIntervalSince1970: 250)); XCTAssertFalse(result.contains { $0.babyID == b.id })
    }

    @MainActor func testCheckInDoesNotMutateMilestonesOrProgress() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let milestoneCount = b.milestoneEvents.count
        let item = try DailyCheckInStore.upsert(in: context, baby: b, prompt: .init(id: "id", text: "Prompt"), note: "", moments: [])
        _ = DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context)
        XCTAssertEqual(b.milestoneEvents.count, milestoneCount)
        XCTAssertTrue(b.photoMemories.isEmpty)
    }

    @MainActor func testValidLinkCreatesMemoryWithCheckInFieldsAndReference() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let date = Date(timeIntervalSince1970: 1_740_000_000)
        let item = DailyCheckIn(baby: b, localDay: date, prompt: "Prompt", note: "Big smile", momentTypes: ["smile", "play"], photoFilename: "photo.jpg")
        b.dailyCheckIns.append(item)
        let memory = DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context)
        XCTAssertEqual(memory?.date, date); XCTAssertEqual(memory?.note, "Big smile")
        XCTAssertEqual(memory?.photoFilename, "photo.jpg"); XCTAssertEqual(memory?.tags.count, 2)
        XCTAssertEqual(item.linkedMemoryID, memory?.id); XCTAssertEqual(memory?.babyID, b.id)
    }

    @MainActor func testEditingUpdatesSameMemoryWithoutDuplicate() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let item = DailyCheckIn(baby: b, localDay: .now, prompt: "P", note: "One")
        b.dailyCheckIns.append(item)
        let first = DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context)
        item.note = "Two"; item.momentTypes = ["cuddle"]
        let second = DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context)
        XCTAssertEqual(first?.id, second?.id); XCTAssertEqual(second?.note, "Two")
        XCTAssertEqual(b.photoMemories.count, 1)
    }

    @MainActor func testInvalidEmptyCheckInCreatesNoMemory() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let item = DailyCheckIn(baby: b, localDay: .now, prompt: "Prompt")
        XCTAssertNil(DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context))
        XCTAssertNil(item.linkedMemoryID); XCTAssertTrue(b.photoMemories.isEmpty)
    }

    @MainActor func testUnlinkKeepsMemory() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let item = DailyCheckIn(baby: b, localDay: .now, prompt: "P", note: "Keep")
        b.dailyCheckIns.append(item)
        let memory = DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context)!
        XCTAssertNil(DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: false, in: context))
        XCTAssertNil(item.linkedMemoryID); XCTAssertTrue(b.photoMemories.contains { $0.id == memory.id })
    }

    @MainActor func testMissingLinkRecreatedOnlyWhenRequestedAndValid() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let item = DailyCheckIn(baby: b, localDay: .now, prompt: "P", note: "")
        item.linkedMemoryID = UUID()
        XCTAssertNil(DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context))
        item.note = "Valid"; item.linkedMemoryID = UUID()
        XCTAssertNil(DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: false, in: context))
        XCTAssertTrue(b.photoMemories.isEmpty)
        XCTAssertNotNil(DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context))
        XCTAssertEqual(b.photoMemories.count, 1)
    }

    @MainActor func testDeletingMemoryDoesNotDeleteCheckIn() throws {
        let context = try container().mainContext, b = baby(); context.insert(b)
        let item = DailyCheckIn(baby: b, localDay: .now, prompt: "P", note: "Valid")
        b.dailyCheckIns.append(item)
        let memory = DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: b, requested: true, in: context)!
        try context.save(); context.delete(memory); try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<DailyCheckIn>()).map(\.id), [item.id])
    }

    func testLocalDayKeysRespectDistinctDaysAndTimeZones() {
        let instant = Date(timeIntervalSince1970: 1_735_689_600) // 2025-01-01 00:00 UTC
        var west = calendar; west.timeZone = TimeZone(secondsFromGMT: -8 * 3600)!
        var east = calendar; east.timeZone = TimeZone(secondsFromGMT: 9 * 3600)!
        XCTAssertEqual(DailyCheckInStore.dayKey(for: instant, calendar: west), "2024-12-31")
        XCTAssertEqual(DailyCheckInStore.dayKey(for: instant, calendar: east), "2025-01-01")
        XCTAssertNotEqual(DailyCheckInStore.dayKey(for: instant, calendar: east), DailyCheckInStore.dayKey(for: instant.addingTimeInterval(86_400), calendar: east))
    }

    func testStableSortingUsesCreatedAtForSameLocalDay() {
        let b = baby(), day = Date(timeIntervalSince1970: 100)
        let older = DailyCheckIn(baby: b, localDay: day, prompt: "P", createdAt: Date(timeIntervalSince1970: 1))
        let newer = DailyCheckIn(baby: b, localDay: day, prompt: "P", createdAt: Date(timeIntervalSince1970: 2))
        XCTAssertEqual(DailyCheckInStore.scoped([older, newer], babyID: b.id).map(\.id), [newer.id, older.id])
    }
}
