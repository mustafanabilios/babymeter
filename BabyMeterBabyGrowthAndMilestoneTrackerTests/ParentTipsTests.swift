import XCTest
import SwiftData
@testable import BabyMeterBabyGrowthAndMilestoneTracker

final class ParentTipsTests: XCTestCase {
    private let babyID = UUID(uuidString: "00000000-0000-0000-0000-000000000123")!
    private let now = Date(timeIntervalSince1970: 1_735_776_000)
    private var calendar: Calendar { var value = Calendar(identifier: .gregorian); value.timeZone = TimeZone(secondsFromGMT: 0)!; return value }
    private func baby(months: Int = 4, id: UUID? = nil) -> Baby {
        Baby(id: id ?? babyID, name: "A", sex: "female", dateOfBirth: calendar.date(byAdding: .month, value: -months, to: now)!)
    }
    private func context(condition: Bool = false, tried: Set<String> = [], emerging: Set<String> = [], fingerprint: String = "general") -> ParentTipContext {
        ParentTipContext(babyID: babyID, ageMonths: 4, hasDiagnosedCondition: condition, emergingMilestoneIDs: emerging, triedActivityIDs: tried, recentMomentTypes: [], hasRecentMemory: false, fingerprint: fingerprint)
    }

    func testExtractsBabyAge() {
        let result = ParentTipContextEngine.make(baby: baby(months: 8), activities: [], memories: [], checkIns: [], now: now, calendar: calendar)
        XCTAssertEqual(result.ageMonths, 8, accuracy: 0.1)
    }
    func testRecentAndOldActivitiesAreSeparated() {
        let subject = baby(); let recent = ActivityRecord(babyID: subject.id, activityID: "e-reach", isSaved: true, isTried: true)
        recent.updatedAt = calendar.date(byAdding: .day, value: -2, to: now)!
        let old = ActivityRecord(babyID: subject.id, activityID: "e-mirror", isTried: true); old.updatedAt = calendar.date(byAdding: .day, value: -8, to: now)!
        let result = ParentTipContextEngine.make(baby: subject, activities: [recent, old], memories: [], checkIns: [], now: now, calendar: calendar)
        XCTAssertEqual(result.recentActivityIDs, ["e-reach"]); XCTAssertEqual(result.triedActivityIDs, ["e-reach"])
    }
    func testMemoryMetadataCountsPhotosFavoritesAndTagsWithoutDependingOnText() {
        let subject = baby(); let memory = PhotoMemory(photoData: Data([1]), note: "private", ageAtMoment: "", babyID: subject.id, title: "private", updatedAt: now, tags: ["family", "first"], isFavorite: true)
        let result = ParentTipContextEngine.make(baby: subject, activities: [], memories: [memory], checkIns: [], now: now, calendar: calendar)
        XCTAssertEqual(result.recentMemoryCount, 1); XCTAssertEqual(result.recentMemoryPhotoCount, 1); XCTAssertEqual(result.recentFavoriteMemoryCount, 1); XCTAssertEqual(result.recentMemoryTags, ["family", "first"])
    }
    func testLegacyRelatedMemoryWithoutBabyIDIsIncluded() {
        let subject = baby(); let memory = PhotoMemory(ageAtMoment: "", updatedAt: now); subject.photoMemories.append(memory)
        XCTAssertTrue(ParentTipContextEngine.make(baby: subject, activities: [], memories: [memory], checkIns: [], now: now, calendar: calendar).hasRecentMemory)
    }
    func testCheckInMomentTypesWorkWithoutNotes() {
        let subject = baby(); let checkIn = DailyCheckIn(baby: subject, localDay: now, prompt: "ignored", note: "", momentTypes: ["play", "sleep"], updatedAt: now)
        let result = ParentTipContextEngine.make(baby: subject, activities: [], memories: [], checkIns: [checkIn], now: now, calendar: calendar)
        XCTAssertEqual(result.recentMomentTypes, ["play", "sleep"]); XCTAssertEqual(result.recentCheckInDays, ["2025-01-02"])
    }
    func testRecognizedMilestonesSeparateAchievedInProgressAndUpcoming() {
        let subject = baby(months: 4); subject.milestoneEvents.append(MilestoneEvent(milestoneId: "fm_4", achievedDate: now)); subject.milestoneEvents.append(MilestoneEvent(milestoneId: "unknown", achievedDate: now))
        let result = ParentTipContextEngine.make(baby: subject, activities: [], memories: [], checkIns: [], now: now, calendar: calendar)
        XCTAssertTrue(result.achievedMilestoneIDs.contains("fm_4")); XCTAssertFalse(result.achievedMilestoneIDs.contains("unknown")); XCTAssertFalse(result.inProgressMilestoneIDs.isEmpty); XCTAssertFalse(result.upcomingMilestoneIDs.isEmpty)
        XCTAssertTrue(result.achievedMilestoneIDs.isDisjoint(with: result.inProgressMilestoneIDs)); XCTAssertTrue(result.inProgressMilestoneIDs.isDisjoint(with: result.upcomingMilestoneIDs))
    }
    func testOtherBabyRecordsAreExcluded() {
        let subject = baby(); let other = UUID(); let activity = ActivityRecord(babyID: other, activityID: "e-reach", isTried: true)
        let memory = PhotoMemory(ageAtMoment: "", babyID: other, updatedAt: now); let otherBaby = baby(id: other); let checkIn = DailyCheckIn(baby: otherBaby, localDay: now, prompt: "", momentTypes: ["play"], updatedAt: now)
        let result = ParentTipContextEngine.make(baby: subject, activities: [activity], memories: [memory], checkIns: [checkIn], now: now, calendar: calendar)
        XCTAssertTrue(result.recentActivityIDs.isEmpty); XCTAssertEqual(result.recentMemoryCount, 0); XCTAssertTrue(result.recentMomentTypes.isEmpty)
    }
    func testMeaningfulMetadataChangesFingerprint() {
        let subject = baby(); let empty = ParentTipContextEngine.make(baby: subject, activities: [], memories: [], checkIns: [], now: now, calendar: calendar)
        let record = ActivityRecord(babyID: subject.id, activityID: "e-reach", isTried: true); record.updatedAt = now
        let populated = ParentTipContextEngine.make(baby: subject, activities: [record], memories: [], checkIns: [], now: now, calendar: calendar)
        XCTAssertNotEqual(empty.fingerprint, populated.fingerprint)
    }
    func testMedicalConditionDoesNotChangeFingerprintOrRanking() {
        let first = baby(); let second = baby(); second.hasDiagnosedCondition = true
        let a = ParentTipContextEngine.make(baby: first, activities: [], memories: [], checkIns: [], now: now, calendar: calendar)
        let b = ParentTipContextEngine.make(baby: second, activities: [], memories: [], checkIns: [], now: now, calendar: calendar)
        XCTAssertEqual(a.fingerprint, b.fingerprint)
        XCTAssertEqual(ParentTipRecommendationService.recommend(context: a, interactions: [], date: now)?.tip.id, ParentTipRecommendationService.recommend(context: b, interactions: [], date: now)?.tip.id)
        XCTAssertTrue(ParentTipRecommendationService.recommend(context: b, interactions: [], date: now)?.reason.contains("clinician") == true)
    }
    func testRecommendationIsDeterministicForDayAndFingerprint() { XCTAssertEqual(ParentTipRecommendationService.recommend(context: context(), interactions: [], date: now)?.tip.id, ParentTipRecommendationService.recommend(context: context(), interactions: [], date: now)?.tip.id) }
    func testShownTipCoolsDownOnLaterDay() {
        let first = ParentTipRecommendationService.recommend(context: context(), interactions: [], date: now, calendar: calendar)!; let history = TipInteraction(baby: baby(), tipID: first.tip.id); history.lastShownAt = now
        XCTAssertNotEqual(ParentTipRecommendationService.recommend(context: context(), interactions: [history], date: calendar.date(byAdding: .day, value: 1, to: now)!, calendar: calendar)?.tip.id, first.tip.id)
    }
    func testDismissalRotatesRecommendationToday() {
        let first = ParentTipRecommendationService.recommend(context: context(), interactions: [], date: now)!; let history = TipInteraction(baby: baby(), tipID: first.tip.id); history.dismissedAt = now
        XCTAssertNotEqual(ParentTipRecommendationService.recommend(context: context(), interactions: [history], date: now)?.tip.id, first.tip.id)
    }
    func testTriedActivityFollowUpHasPriority() { XCTAssertEqual(ParentTipRecommendationService.recommend(context: context(tried: ["e-reach"]), interactions: [], date: now)?.tip.activityID, "e-reach") }
    func testAchievedMilestoneDoesNotDriveEmergingReason() { XCTAssertFalse(ParentTipRecommendationService.recommend(context: ParentTipContext(babyID: babyID, ageMonths: 4, hasDiagnosedCondition: false, achievedMilestoneIDs: ["fm_4"], fingerprint: "a"), interactions: [])?.reason.contains("emerging") == true) }
    func testCatalogHasUniqueIDsCompleteCoverageAndEffortLabels() {
        XCTAssertEqual(Set(ParentTipCatalog.all.map(\.id)).count, ParentTipCatalog.all.count)
        for age in [0.0, 3, 6, 9, 12, 18, 24, 36, 60] { XCTAssertTrue(ParentTipCatalog.all.contains { $0.applies(at: age) }, "missing age \(age)") }
        XCTAssertTrue(Set(ParentTipCatalog.all.map { $0.effort.title }).isSubset(of: ["1 minute", "5 minutes", "Whenever it feels right"]))
        XCTAssertTrue(ParentTipCatalog.all.allSatisfy { !$0.purpose.isEmpty && !$0.title.isEmpty && !$0.steps.isEmpty })
    }
    func testCatalogReferencesAndMissingReferencesAreSafe() {
        for tip in ParentTipCatalog.all { if tip.activityID != nil { XCTAssertNotNil(ParentTipCatalog.activity(for: tip), tip.id) }; if tip.milestoneID != nil { XCTAssertNotNil(ParentTipCatalog.milestone(for: tip), tip.id) } }
        let missing = ParentTip(id: "missing", title: "x", category: .play, effort: .oneMinute, minimumMonths: 0, maximumMonths: 1, purpose: "x", steps: [], observation: "", easier: "", retry: "", safety: "", activityID: "missing", milestoneID: "missing")
        XCTAssertNil(ParentTipCatalog.activity(for: missing)); XCTAssertNil(ParentTipCatalog.milestone(for: missing))
    }
    func testSparseAndHighlyPopulatedContextsRecommendAgeApplicableTips() {
        let sparse = context(); let dense = ParentTipContext(babyID: babyID, ageMonths: 4, hasDiagnosedCondition: false, achievedMilestoneIDs: ["so_2"], inProgressMilestoneIDs: ["fm_4"], upcomingMilestoneIDs: ["la_6"], recentActivityIDs: ["e-reach"], triedActivityIDs: ["e-reach"], recentMomentTypes: ["play"], recentCheckInDays: ["2025-01-02"], recentMemoryCount: 20, recentMemoryPhotoCount: 10, recentFavoriteMemoryCount: 5, recentMemoryTags: ["family"], fingerprint: "dense")
        XCTAssertTrue(ParentTipRecommendationService.recommend(context: sparse, interactions: [], date: now)!.tip.applies(at: 4)); XCTAssertTrue(ParentTipRecommendationService.recommend(context: dense, interactions: [], date: now)!.tip.applies(at: 4))
    }
    @MainActor func testSavedAndTriedPersistenceAndSaveToggling() throws {
        let container = try ModelContainer(for: Baby.self, TipInteraction.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true)); let model = container.mainContext; let subject = baby(); model.insert(subject)
        try TipInteractionStore.record(.save, tipID: "early-reach", baby: subject, in: model, at: now); XCTAssertNotNil(subject.tipInteractions.first?.savedAt)
        try TipInteractionStore.record(.save, tipID: "early-reach", baby: subject, in: model, at: now); XCTAssertNil(subject.tipInteractions.first?.savedAt)
        try TipInteractionStore.record(.tried, tipID: "early-reach", baby: subject, in: model, at: now); XCTAssertNotNil(subject.tipInteractions.first?.triedAt)
    }
    @MainActor func testTipInteractionsStrictlyDoNotMutateCoreCollectionsOrProgress() throws {
        let container = try ModelContainer(for: Baby.self, TipInteraction.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true)); let model = container.mainContext; let subject = baby(); model.insert(subject)
        let before = [subject.growthLogs.count, subject.milestoneEvents.count, subject.teethingRecords.count, subject.nurseChatMessages.count, subject.growthStorySnapshots.count, subject.photoMemories.count, subject.dailyCheckIns.count]
        let summary = MilestoneProgress.summary(for: subject, referenceDate: now)
        try TipInteractionStore.record(.shown, tipID: "early-reach", baby: subject, in: model); try TipInteractionStore.record(.dismiss, tipID: "early-reach", baby: subject, in: model)
        XCTAssertEqual(before, [subject.growthLogs.count, subject.milestoneEvents.count, subject.teethingRecords.count, subject.nurseChatMessages.count, subject.growthStorySnapshots.count, subject.photoMemories.count, subject.dailyCheckIns.count]); XCTAssertEqual(summary, MilestoneProgress.summary(for: subject, referenceDate: now))
    }
}
