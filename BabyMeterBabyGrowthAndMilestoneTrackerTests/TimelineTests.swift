import Foundation
import SwiftData
import Testing
@testable import BabyMeterBabyGrowthAndMilestoneTracker

@Suite("Unified Timeline") @MainActor
struct TimelineTests {
    private func context() throws -> ModelContext {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return ModelContext(try ModelContainer(for: TimelineMoment.self, configurations: configuration))
    }

    @Test("Every moment kind round-trips")
    func allKinds() throws {
        let context = try context()
        let babyID = UUID()
        for kind in TimelineMomentKind.allCases { context.insert(TimelineMoment(babyID: babyID, kind: kind, title: kind.rawValue)) }
        try context.save()
        let values = try context.fetch(FetchDescriptor<TimelineMoment>())
        #expect(Set(values.map(\.kind)) == Set(TimelineMomentKind.allCases))
    }

    @Test("Repository scopes, searches, filters favorites, and orders")
    func querying() throws {
        let context = try context()
        let first = UUID(), second = UUID()
        let favorite = TimelineMoment(babyID: first, kind: .diary, date: Date(timeIntervalSince1970: 2), title: "First smile", tags: ["sweet"], isFavorite: true)
        context.insert(favorite)
        context.insert(TimelineMoment(babyID: first, kind: .moment, date: Date(timeIntervalSince1970: 1), title: "Bath"))
        context.insert(TimelineMoment(babyID: second, kind: .diary, title: "First smile"))
        try context.save()
        let repository = TimelineRepository(context: context)
        #expect(try repository.moments(babyID: first).count == 2)
        #expect(try repository.moments(babyID: first, filter: .favorites).map(\.id) == [favorite.id])
        #expect(try repository.moments(babyID: first, search: "SMILE").map(\.id) == [favorite.id])
        #expect(try repository.moments(babyID: first, search: "sweet").map(\.id) == [favorite.id])
    }

    @Test("Age snapshot and date edit recomputation are deterministic")
    func age() {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let birth = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1))!
        let item = TimelineMoment(babyID: UUID(), kind: .moment, date: calendar.date(from: DateComponents(year: 2024, month: 3, day: 5))!)
        item.recomputeAge(birthDate: birth, calendar: calendar)
        #expect(item.ageSnapshot == TimelineAgeSnapshot(months: 2, days: 4))
    }

    @Test("Projection deletion retains linked identity and photo removal retains moment")
    func safeProjectionChanges() throws {
        let context = try context()
        let linked = UUID()
        let item = TimelineMoment(babyID: UUID(), kind: .diary, source: .diaryEntry, sourceRecordID: linked.uuidString, photoFilename: "one.jpg")
        item.linkedRecordID = linked
        context.insert(item); try context.save()
        item.photoFilename = nil; item.legacyPhotoData = Data(); try context.save()
        #expect(try context.fetch(FetchDescriptor<TimelineMoment>()).count == 1)
        try TimelineRepository(context: context).deleteProjection(item)
        let retained = try #require(context.fetch(FetchDescriptor<TimelineMoment>()).first)
        #expect(retained.isHidden)
        #expect(try TimelineRepository(context: context).moments(babyID: item.babyID).isEmpty)
        #expect(linked.uuidString == item.sourceRecordID)
    }
}
