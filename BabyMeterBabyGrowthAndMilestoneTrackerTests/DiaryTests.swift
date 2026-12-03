import XCTest
import SwiftData
import UIKit
#if canImport(PDFKit)
import PDFKit
#endif
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class DiaryTests: XCTestCase {
    private let babyID = UUID()

    private func entry(
        _ title: String,
        body: String = "A memory",
        date: Date = .now,
        tags: [String] = [],
        favorite: Bool = false,
        babyID: UUID? = nil
    ) -> DiaryEntry {
        DiaryEntry(
            babyID: babyID ?? self.babyID,
            title: title,
            body: body,
            date: date,
            isFavorite: favorite,
            tags: tags
        )
    }

    @MainActor
    private func container() throws -> ModelContainer {
        try ModelContainer(
            for: Baby.self, GrowthLog.self, MilestoneEvent.self, TeethingRecord.self,
            NurseChatMessage.self, GrowthStorySnapshot.self, PhotoMemory.self,
            ActivityRecord.self, DiaryEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    func testRequiredTitleAndBodyValidation() {
        XCTAssertNotNil(DiaryStore.validationMessage(title: " \n ", body: "Story"))
        XCTAssertNotNil(DiaryStore.validationMessage(title: "A day", body: " \n "))
        XCTAssertNil(DiaryStore.validationMessage(title: "A day", body: "A story"))
    }

    @MainActor
    func testCreatePersistsAllDiaryFields() throws {
        let context = try container().mainContext
        let memory = entry("First cuddle", body: "At home", tags: ["Firsts"], favorite: true)
        context.insert(memory)
        try context.save()

        let saved = try XCTUnwrap(context.fetch(FetchDescriptor<DiaryEntry>()).first)
        XCTAssertEqual(saved.id, memory.id)
        XCTAssertEqual(saved.title, "First cuddle")
        XCTAssertEqual(saved.body, "At home")
        XCTAssertEqual(saved.tags, ["Firsts"])
        XCTAssertTrue(saved.isFavorite)
    }

    @MainActor
    func testUpdatePersistsAndAdvancesUpdatedAt() throws {
        let context = try container().mainContext
        let memory = entry("Before")
        context.insert(memory)
        try context.save()
        let originalUpdate = memory.updatedAt

        memory.title = "After"
        memory.body = "Edited story"
        memory.updatedAt = originalUpdate.addingTimeInterval(5)
        try context.save()

        let saved = try XCTUnwrap(context.fetch(FetchDescriptor<DiaryEntry>()).first)
        XCTAssertEqual(saved.title, "After")
        XCTAssertEqual(saved.body, "Edited story")
        XCTAssertGreaterThan(saved.updatedAt, originalUpdate)
    }

    func testCategoryAndFavoriteFilters() {
        let first = entry("Smile", tags: ["Firsts"])
        let funny = entry("Giggles", tags: ["Funny moments"])
        let favorite = entry("Cuddle", favorite: true)
        let all = [first, funny, favorite]

        XCTAssertEqual(filtered(all, home: .firsts), [first.id])
        XCTAssertEqual(filtered(all, home: .funny), [funny.id])
        XCTAssertEqual(filtered(all, home: .favorites), [favorite.id])
    }

    func testThisWeekAndThisMonthFilters() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 6, day: 18, hour: 12)))
        let thisWeek = entry("Week", date: now.addingTimeInterval(-86_400))
        let thisMonth = entry("Month", date: try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 6, day: 2))))
        let old = entry("Old", date: try XCTUnwrap(calendar.date(from: DateComponents(year: 2025, month: 5, day: 1))))

        let weekFilter = DiaryStore.filter(for: .thisWeek, search: "", now: now, calendar: calendar)
        let monthFilter = DiaryStore.filter(for: .thisMonth, search: "", now: now, calendar: calendar)
        XCTAssertEqual(ids([thisWeek, thisMonth, old], weekFilter), [thisWeek.id])
        XCTAssertEqual(Set(ids([thisWeek, thisMonth, old], monthFilter)), Set([thisWeek.id, thisMonth.id]))
    }

    func testArbitraryInclusiveDateRange() throws {
        let start = Date(timeIntervalSince1970: 100)
        let end = Date(timeIntervalSince1970: 200)
        let before = entry("Before", date: start.addingTimeInterval(-1))
        let atStart = entry("Start", date: start)
        let atEnd = entry("End", date: end)
        let after = entry("After", date: end.addingTimeInterval(1))
        let filter = DiaryFilter(startDate: start, endDate: end)

        XCTAssertEqual(Set(ids([before, atStart, atEnd, after], filter)), Set([atStart.id, atEnd.id]))
    }

    func testSearchesTitleBodyTagsAndFormattedDate() {
        let date = Date(timeIntervalSince1970: 1_735_689_600) // January 1, 2025 UTC
        let title = entry("Moonlight walk", date: date)
        let body = entry("Evening", body: "Splashing in the bath", date: date)
        let tag = entry("Family day", date: date, tags: ["Grandparents"])
        let all = [title, body, tag]

        XCTAssertEqual(ids(all, DiaryFilter(search: "moonlight")), [title.id])
        XCTAssertEqual(ids(all, DiaryFilter(search: "SPLASHING")), [body.id])
        XCTAssertEqual(ids(all, DiaryFilter(search: "grandparents")), [tag.id])
        let formatted = date.formatted(date: .long, time: .omitted)
        XCTAssertEqual(Set(ids(all, DiaryFilter(search: formatted))), Set(all.map(\.id)))
    }

    func testPerBabyScoping() {
        let mine = entry("Mine")
        let theirs = entry("Theirs", babyID: UUID())
        XCTAssertEqual(ids([mine, theirs], DiaryFilter()), [mine.id])
    }

    func testNewestAndOldestUseCreatedAtAsStableDateTieBreaker() {
        let date = Date(timeIntervalSince1970: 500)
        let earlierCreated = entry("Earlier created", date: date)
        let laterCreated = entry("Later created", date: date)
        earlierCreated.createdAt = Date(timeIntervalSince1970: 10)
        laterCreated.createdAt = Date(timeIntervalSince1970: 20)

        XCTAssertEqual(DiaryStore.filtered([earlierCreated, laterCreated], babyID: babyID, filter: .init(), sort: .newest).map(\.id), [laterCreated.id, earlierCreated.id])
        XCTAssertEqual(DiaryStore.filtered([laterCreated, earlierCreated], babyID: babyID, filter: .init(), sort: .oldest).map(\.id), [earlierCreated.id, laterCreated.id])
    }

    @MainActor
    func testConfirmedDeletionFunctionPersistsDeletion() throws {
        let context = try container().mainContext
        let memory = entry("Delete me")
        context.insert(memory)
        try context.save()

        try DiaryStore.delete(memory, from: context)

        XCTAssertTrue(try context.fetch(FetchDescriptor<DiaryEntry>()).isEmpty)
    }

    @MainActor
    func testDiaryCRUDDoesNotAlterMilestoneGrowthOrTeethingData() throws {
        let context = try container().mainContext
        let baby = Baby(name: "Mia", sex: "female", dateOfBirth: .now)
        baby.milestoneEvents.append(MilestoneEvent(milestoneId: "existing"))
        baby.growthLogs.append(GrowthLog(weightKg: 5.2))
        baby.teethingRecords.append(TeethingRecord(toothName: "Lower central incisor"))
        context.insert(baby)
        try context.save()
        let before = try healthCounts(context)

        let memory = entry("Diary only", babyID: baby.id)
        context.insert(memory)
        try context.save()
        memory.body = "Updated"
        memory.updatedAt = .now.addingTimeInterval(1)
        try context.save()
        try DiaryStore.delete(memory, from: context)

        XCTAssertEqual(try healthCounts(context), before)
    }

    func testPDFRejectsNoEntries() {
        XCTAssertThrowsError(try DiaryPDFExporter.makePDF(entries: [], babyName: "Mia", options: .init(title: "Diary")))
    }

    func testOneEntryCreatesValidPDFPage() throws {
        let url = try makePDF([entry("A lovely day")])
        XCTAssertGreaterThan(try Data(contentsOf: url).count, 1_000)
        #if canImport(PDFKit)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(PDFDocument(url: url)).pageCount, 1)
        #endif
    }

    func testVeryLongTextCreatesMultiplePDFPages() throws {
        let long = entry("Our long day", body: String(repeating: "A gentle detail from this wonderful memory. ", count: 1_500))
        let url = try makePDF([long])
        #if canImport(PDFKit)
        XCTAssertGreaterThan(try XCTUnwrap(PDFDocument(url: url)).pageCount, 2)
        #else
        XCTAssertGreaterThan(try Data(contentsOf: url).count, 10_000)
        #endif
    }

    func testMissingPhotoReferenceDoesNotFailPDF() throws {
        let memory = DiaryEntry(babyID: babyID, title: "Missing photo", body: "Still exports", photoFilename: "gone.jpg")
        XCTAssertNoThrow(try makePDF([memory]))
    }

    func testSuppliedPhotoProducesPDF() throws {
        let memory = entry("With photo")
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40))
        let image = renderer.image { context in UIColor.systemPink.setFill(); context.fill(CGRect(x: 0, y: 0, width: 40, height: 40)) }
        let data = try XCTUnwrap(image.pngData())
        let url = try DiaryPDFExporter.makePDF(entries: [memory], babyName: "Mia", options: .init(title: "Diary"), photoData: [memory.id: data])
        #if canImport(PDFKit)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(PDFDocument(url: url)).pageCount, 1)
        #endif
        XCTAssertGreaterThan(try Data(contentsOf: url).count, 1_000)
    }

    private func filtered(_ entries: [DiaryEntry], home: DiaryHomeFilter) -> [UUID] {
        ids(entries, DiaryStore.filter(for: home, search: ""))
    }

    private func ids(_ entries: [DiaryEntry], _ filter: DiaryFilter) -> [UUID] {
        DiaryStore.filtered(entries, babyID: babyID, filter: filter, sort: .newest).map(\.id)
    }

    @MainActor
    private func healthCounts(_ context: ModelContext) throws -> [Int] {
        [try context.fetchCount(FetchDescriptor<MilestoneEvent>()),
         try context.fetchCount(FetchDescriptor<GrowthLog>()),
         try context.fetchCount(FetchDescriptor<TeethingRecord>())]
    }

    private func makePDF(_ entries: [DiaryEntry]) throws -> URL {
        try DiaryPDFExporter.makePDF(entries: entries, babyName: "Mia", options: .init(title: "Mia’s Diary"))
    }
}
