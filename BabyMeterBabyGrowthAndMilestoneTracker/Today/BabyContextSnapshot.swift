import Foundation

/// A deterministic, privacy-minimized view of the active baby's local metadata.
/// It deliberately has no fields capable of carrying names, birth dates, notes, media,
/// questions, answers, or other parent-authored text.
struct BabyContextSnapshot: Equatable, Sendable {
    struct ActivityState: Equatable, Sendable {
        let id: String
        let isSaved: Bool
        let isTried: Bool
    }
    struct Settings: Equatable, Sendable {
        var parentTipsEnabled = true
        var activitiesEnabled = true
        var includeMilestones = true
        var includeTimelineMetadata = true
    }

    let babyID: UUID
    let ageMonths: Int
    let ageBand: String
    let recognizedMilestoneIDs: [String]
    let activities: [ActivityState]
    let timelineKinds: [String]
    let checkInDayKeys: [String]
    let checkInTypes: [String]
    let hasSavedGuidance: Bool
    let shownTipIDs: [String]
    let savedTipIDs: [String]
    let triedTipIDs: [String]
    let dismissedTipIDs: [String]
    let settings: Settings
}

enum BabyContextSnapshotBuilder {
    static func make(
        baby: Baby,
        activities: [ActivityRecord],
        moments: [TimelineMoment],
        checkIns: [DailyCheckIn],
        tips: [TipInteraction],
        settings: BabyContextSnapshot.Settings = .init(),
        now: Date = .now,
        calendar: Calendar = .current
    ) -> BabyContextSnapshot {
        let age = max(0, Int(AgeFormatter.ageInMonths(for: baby.dateOfBirth, on: now).rounded(.down)))
        let knownMilestones = Set(MilestoneSeedData.all.map(\.id))
        let milestoneIDs = settings.includeMilestones
            ? Set(baby.milestoneEvents.map(\.milestoneId).filter(knownMilestones.contains)).sorted() : []
        let knownActivityIDs = Set(ActivityCatalog.all.map(\.id))
        let scopedActivities = activities.filter { $0.babyID == baby.id && knownActivityIDs.contains($0.activityID) }
            .map { BabyContextSnapshot.ActivityState(id: $0.activityID, isSaved: $0.isSaved, isTried: $0.isTried) }
            .sorted { $0.id < $1.id }
        let scopedMoments = moments.filter { $0.babyID == baby.id }
        let kinds = settings.includeTimelineMetadata ? Set(scopedMoments.map(\.kindRaw)).sorted() : []
        let scopedChecks = checkIns.filter { $0.babyID == baby.id }
        let dayKeys = Set(scopedChecks.map { $0.calendarDayKey.isEmpty ? dayKey($0.localDay, calendar: calendar) : $0.calendarDayKey }).sorted()
        let types = Set(scopedChecks.flatMap(\.momentTypes)).sorted()
        let scopedTips = tips.filter { $0.babyID == baby.id }
        return BabyContextSnapshot(
            babyID: baby.id, ageMonths: age, ageBand: AgeBand.band(for: Double(age)).rawValue,
            recognizedMilestoneIDs: milestoneIDs, activities: scopedActivities,
            timelineKinds: kinds, checkInDayKeys: dayKeys, checkInTypes: types,
            hasSavedGuidance: scopedMoments.contains { $0.kind == .guidance } || !baby.nurseChatMessages.isEmpty,
            shownTipIDs: scopedTips.filter { $0.lastShownAt != nil }.map(\.tipID).sorted(),
            savedTipIDs: scopedTips.filter { $0.savedAt != nil }.map(\.tipID).sorted(),
            triedTipIDs: scopedTips.filter { $0.triedAt != nil }.map(\.tipID).sorted(),
            dismissedTipIDs: scopedTips.filter { $0.dismissedAt != nil }.map(\.tipID).sorted(), settings: settings)
    }

    private static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let value = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", value.year ?? 0, value.month ?? 0, value.day ?? 0)
    }
}
