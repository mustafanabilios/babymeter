import XCTest
import SwiftData
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class MemoriesGrowthStoryTests: XCTestCase {
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func memory(_ note: String = "Moment", date: Date = .now, babyID: UUID? = nil,
                        title: String? = nil, photo: Bool = false, tags: [String] = [],
                        favorite: Bool = false, createdAt: Date = .now, id: UUID = UUID()) -> PhotoMemory {
        PhotoMemory(id: id, photoData: photo ? Data([1]) : Data(), note: note, ageAtMoment: "",
                    date: date, babyID: babyID, title: title, createdAt: createdAt,
                    tags: tags, isFavorite: favorite)
    }

    @MainActor private func container() throws -> ModelContainer {
        try ModelContainer(for: Baby.self, GrowthLog.self, MilestoneEvent.self, TeethingRecord.self,
                           NurseChatMessage.self, GrowthStorySnapshot.self, PhotoMemory.self,
                           ActivityRecord.self, DiaryEntry.self,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    func testValidationRequiresNoteOrPhoto() {
        XCTAssertFalse(MemoryStore.isValid(note: " \n ", hasPhoto: false))
        XCTAssertTrue(MemoryStore.isValid(note: " a memory ", hasPhoto: false))
        XCTAssertTrue(MemoryStore.isValid(note: "", hasPhoto: true))
    }

    func testUnlimitedRecordsAndBabyScopingIncludesLegacyRelationshipRecords() {
        let babyID = UUID(), otherID = UUID()
        let owned = (0..<251).map { memory("Moment \($0)", date: Date(timeIntervalSince1970: Double($0)), babyID: babyID) }
        let legacy = memory("Legacy", babyID: nil)
        let other = memory("Other", babyID: otherID)
        let result = MemoryStore.filtered(owned + [legacy, other], babyID: babyID, filter: MemoryFilter())
        XCTAssertEqual(result.count, 252)
        XCTAssertTrue(result.contains { $0.id == legacy.id })
        XCTAssertFalse(result.contains { $0.id == other.id })
    }

    @MainActor func testEditAndDeletePersist() throws {
        let context = try container().mainContext
        let item = memory("Before", babyID: UUID())
        context.insert(item); try context.save()
        item.note = "After"; item.updatedAt = item.updatedAt.addingTimeInterval(1); try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<PhotoMemory>()).first?.note, "After")
        context.delete(item); try context.save()
        XCTAssertTrue(try context.fetch(FetchDescriptor<PhotoMemory>()).isEmpty)
    }

    func testSearchMatchesNoteTagAndFormattedDate() throws {
        let babyID = UUID()
        let date = try XCTUnwrap(utc.date(from: DateComponents(year: 2025, month: 6, day: 18)))
        let items = [memory("sleepy cuddle", date: date, babyID: babyID),
                     memory("other", date: date.addingTimeInterval(86_400), babyID: babyID, tags: ["Grandma"])]
        XCTAssertEqual(MemoryStore.filtered(items, babyID: babyID, filter: .init(search: "sleepy")).count, 1)
        XCTAssertEqual(MemoryStore.filtered(items, babyID: babyID, filter: .init(search: "grandma")).count, 1)
        let formatted = date.formatted(date: .numeric, time: .omitted)
        XCTAssertTrue(MemoryStore.filtered(items, babyID: babyID, filter: .init(search: formatted)).contains { $0.id == items[0].id })
    }

    func testEveryFixedCategory() throws {
        let babyID = UUID(), now = try XCTUnwrap(utc.date(from: DateComponents(year: 2025, month: 6, day: 18)))
        let photo = memory("photo", date: now, babyID: babyID, photo: true)
        let favorite = memory("favorite", date: now.addingTimeInterval(-1), babyID: babyID, favorite: true)
        let first = memory("first", date: now.addingTimeInterval(-2), babyID: babyID, tags: ["fIrStS"])
        let old = memory("old", date: try XCTUnwrap(utc.date(byAdding: .month, value: -1, to: now)), babyID: babyID)
        let all = [photo, favorite, first, old]
        func ids(_ category: MemoryCategory) -> Set<UUID> {
            Set(MemoryStore.filtered(all, babyID: babyID, filter: .init(category: category), now: now, calendar: utc).map(\.id))
        }
        XCTAssertEqual(ids(.all), Set(all.map(\.id)))
        XCTAssertEqual(ids(.photos), [photo.id]); XCTAssertEqual(ids(.favorites), [favorite.id])
        XCTAssertEqual(ids(.firsts), [first.id]); XCTAssertEqual(ids(.thisMonth), [photo.id, favorite.id, first.id])
    }

    func testNewestAndOldestHaveStableTieBreaks() {
        let babyID = UUID(), date = Date(timeIntervalSince1970: 100)
        let earlier = memory(date: date, babyID: babyID, createdAt: date)
        let later = memory(date: date, babyID: babyID, createdAt: date.addingTimeInterval(1))
        let newest = MemoryStore.filtered([earlier, later], babyID: babyID, filter: .init(newestFirst: true))
        let oldest = MemoryStore.filtered([later, earlier], babyID: babyID, filter: .init(newestFirst: false))
        XCTAssertEqual(newest.map(\.id), [later.id, earlier.id]); XCTAssertEqual(oldest.map(\.id), [earlier.id, later.id])
        XCTAssertEqual(MemoryStore.filtered([later, earlier], babyID: babyID, filter: .init()).map(\.id), newest.map(\.id))
    }

    func testStoryEmptyMemoryOnlyMilestoneOnlyAndMany() {
        let baby = Baby(name: "A", sex: "female", dateOfBirth: .now)
        XCTAssertTrue(GrowthStoryBuilder.build(baby: baby).items.isEmpty)
        baby.photoMemories.append(memory(babyID: baby.id))
        var story = GrowthStoryBuilder.build(baby: baby)
        XCTAssertEqual(story.memoryCount, 1); XCTAssertEqual(story.milestoneCount, 0); XCTAssertEqual(story.items.count, 1)
        baby.photoMemories.removeAll(); baby.milestoneEvents.append(MilestoneEvent(milestoneId: "so_2"))
        story = GrowthStoryBuilder.build(baby: baby)
        XCTAssertEqual(story.memoryCount, 0); XCTAssertEqual(story.milestoneCount, 1); XCTAssertEqual(story.items.count, 1)
        baby.photoMemories.append(memory(babyID: baby.id)); baby.photoMemories.append(memory("Two", babyID: baby.id))
        XCTAssertEqual(GrowthStoryBuilder.build(baby: baby).items.count, 3)
    }

    func testStoryAgeCalculationAndDeterministicTieOrdering() throws {
        let birth = try XCTUnwrap(utc.date(from: DateComponents(year: 2025, month: 1, day: 15)))
        let baby = Baby(name: "A", sex: "male", dateOfBirth: birth)
        let date = try XCTUnwrap(utc.date(byAdding: .month, value: 2, to: birth))
        baby.photoMemories = [memory("B", date: date, babyID: baby.id), memory("A", date: date, babyID: baby.id)]
        let first = GrowthStoryBuilder.build(baby: baby, calendar: utc)
        let second = GrowthStoryBuilder.build(baby: baby, calendar: utc)
        XCTAssertEqual(first.chapters.map(\.id), [2])
        XCTAssertEqual(first.items.map(\.id), second.items.map(\.id))
        XCTAssertEqual(first.items.map(\.id), first.items.map(\.id).sorted())
    }

    func testUnknownAndUnloggedMilestonesAreExcludedAndBuilderDoesNotMutateEvents() {
        let baby = Baby(name: "A", sex: "female", dateOfBirth: .now)
        let known = MilestoneEvent(milestoneId: "so_2", note: "kept")
        let unknown = MilestoneEvent(milestoneId: "not-real")
        baby.milestoneEvents = [known, unknown]
        let before = baby.milestoneEvents.map { ($0.id, $0.milestoneId, $0.achievedDate, $0.note) }
        let story = GrowthStoryBuilder.build(baby: baby)
        XCTAssertEqual(story.milestoneCount, 1)
        XCTAssertEqual(baby.milestoneEvents.count, before.count)
        for (event, old) in zip(baby.milestoneEvents, before) {
            XCTAssertEqual(event.id, old.0); XCTAssertEqual(event.milestoneId, old.1)
            XCTAssertEqual(event.achievedDate, old.2); XCTAssertEqual(event.note, old.3)
        }
    }

    func testMissingPhotoFallsBackWithoutDroppingTextMemory() {
        let baby = Baby(name: "A", sex: "male", dateOfBirth: .now)
        let item = memory("words only", babyID: baby.id)
        item.photoFilename = "definitely-missing.jpg"
        baby.photoMemories.append(item)
        let story = GrowthStoryBuilder.build(baby: baby)
        XCTAssertEqual(story.memoryCount, 1)
        XCTAssertEqual(story.items.first?.detail, "words only")
    }
}
