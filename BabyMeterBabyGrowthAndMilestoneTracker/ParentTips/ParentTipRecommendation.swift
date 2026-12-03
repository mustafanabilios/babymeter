import Foundation
import SwiftData

struct ParentTipContext: Equatable {
    let babyID: UUID
    let ageMonths: Double
    let hasDiagnosedCondition: Bool
    let achievedMilestoneIDs: Set<String>
    let inProgressMilestoneIDs: Set<String>
    let upcomingMilestoneIDs: Set<String>
    let recentActivityIDs: Set<String>
    let triedActivityIDs: Set<String>
    let recentMomentTypes: Set<String>
    let recentCheckInDays: [String]
    let recentMemoryCount: Int
    let recentMemoryPhotoCount: Int
    let recentFavoriteMemoryCount: Int
    let recentMemoryTags: Set<String>
    let fingerprint: String

    var hasRecentMemory: Bool { recentMemoryCount > 0 }

    init(babyID: UUID, ageMonths: Double, hasDiagnosedCondition: Bool, achievedMilestoneIDs: Set<String> = [], inProgressMilestoneIDs: Set<String> = [], upcomingMilestoneIDs: Set<String> = [], recentActivityIDs: Set<String> = [], triedActivityIDs: Set<String> = [], recentMomentTypes: Set<String> = [], recentCheckInDays: [String] = [], recentMemoryCount: Int = 0, recentMemoryPhotoCount: Int = 0, recentFavoriteMemoryCount: Int = 0, recentMemoryTags: Set<String> = [], fingerprint: String) {
        self.babyID = babyID; self.ageMonths = ageMonths; self.hasDiagnosedCondition = hasDiagnosedCondition
        self.achievedMilestoneIDs = achievedMilestoneIDs; self.inProgressMilestoneIDs = inProgressMilestoneIDs; self.upcomingMilestoneIDs = upcomingMilestoneIDs
        self.recentActivityIDs = recentActivityIDs; self.triedActivityIDs = triedActivityIDs; self.recentMomentTypes = recentMomentTypes; self.recentCheckInDays = recentCheckInDays
        self.recentMemoryCount = recentMemoryCount; self.recentMemoryPhotoCount = recentMemoryPhotoCount; self.recentFavoriteMemoryCount = recentFavoriteMemoryCount; self.recentMemoryTags = recentMemoryTags; self.fingerprint = fingerprint
    }

    init(babyID: UUID, ageMonths: Double, hasDiagnosedCondition: Bool, emergingMilestoneIDs: Set<String>, triedActivityIDs: Set<String>, recentMomentTypes: Set<String>, hasRecentMemory: Bool, fingerprint: String) {
        self.init(babyID: babyID, ageMonths: ageMonths, hasDiagnosedCondition: hasDiagnosedCondition, inProgressMilestoneIDs: emergingMilestoneIDs, triedActivityIDs: triedActivityIDs, recentMomentTypes: recentMomentTypes, recentMemoryCount: hasRecentMemory ? 1 : 0, fingerprint: fingerprint)
    }
}

enum ParentTipContextEngine {
    static let recentDays = 7

    /// Reads metadata only. Memory title/note/caption and Check-in prompt/note are deliberately never accessed.
    static func make(baby: Baby, activities: [ActivityRecord], memories: [PhotoMemory], checkIns: [DailyCheckIn], now: Date = .now, calendar: Calendar = .current) -> ParentTipContext {
        let age = AgeFormatter.ageInMonths(for: baby.dateOfBirth, on: now)
        let seedIDs = Set(MilestoneSeedData.all.map(\.id))
        let items = MilestoneProgress.items(ageMonths: age, events: baby.milestoneEvents).filter { seedIDs.contains($0.milestone.id) }
        let achieved = Set(items.compactMap { $0.status.isAchieved ? $0.id : nil })
        let inProgress = Set(items.compactMap { if case .inProgress = $0.status { return $0.id }; return nil })
        let upcoming = Set(items.compactMap { if case .upcoming = $0.status { return $0.id }; return nil })
        let cutoff = calendar.date(byAdding: .day, value: -recentDays, to: now) ?? now
        let recentActivities = activities.filter { $0.babyID == baby.id && $0.updatedAt >= cutoff }
        let recentActivityIDs = Set(recentActivities.map(\.activityID))
        let tried = Set(recentActivities.filter(\.isTried).map(\.activityID))
        let scopedCheckIns = checkIns.filter { $0.babyID == baby.id && $0.updatedAt >= cutoff }
        let moments = Set(scopedCheckIns.flatMap(\.momentTypes))
        let checkInDays = scopedCheckIns.map { dayKey($0.localDay, calendar: calendar) }.sorted()
        let relatedIDs = Set(baby.photoMemories.map(\.id))
        let scopedMemories = memories.filter { ($0.babyID == baby.id || ($0.babyID == nil && relatedIDs.contains($0.id))) && $0.updatedAt >= cutoff }
        let photoCount = scopedMemories.filter { !$0.photoData.isEmpty || $0.photoFilename != nil }.count
        let favoriteCount = scopedMemories.filter(\.isFavorite).count
        let tags = Set(scopedMemories.flatMap(\.tags))
        let parts = [AgeBand.band(for: age).rawValue, achieved.sorted().joined(separator: ","), inProgress.sorted().joined(separator: ","), upcoming.sorted().joined(separator: ","), recentActivityIDs.sorted().joined(separator: ","), tried.sorted().joined(separator: ","), moments.sorted().joined(separator: ","), checkInDays.joined(separator: ","), "m:\(scopedMemories.count):\(photoCount):\(favoriteCount):\(tags.sorted().joined(separator: ","))"]
        return ParentTipContext(babyID: baby.id, ageMonths: age, hasDiagnosedCondition: baby.hasDiagnosedCondition, achievedMilestoneIDs: achieved, inProgressMilestoneIDs: inProgress, upcomingMilestoneIDs: upcoming, recentActivityIDs: recentActivityIDs, triedActivityIDs: tried, recentMomentTypes: moments, recentCheckInDays: checkInDays, recentMemoryCount: scopedMemories.count, recentMemoryPhotoCount: photoCount, recentFavoriteMemoryCount: favoriteCount, recentMemoryTags: tags, fingerprint: parts.joined(separator: "|"))
    }

    private static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

struct ParentTipRecommendation: Equatable { let tip: ParentTip; let reason: String }

enum ParentTipRecommendationService {
    static let cooldownDays = 10
    static func recommend(context: ParentTipContext, interactions: [TipInteraction], date: Date = .now, calendar: Calendar = .current) -> ParentTipRecommendation? {
        let scoped = interactions.filter { $0.babyID == context.babyID }
        let startToday = calendar.startOfDay(for: date)
        let cutoff = calendar.date(byAdding: .day, value: -cooldownDays, to: startToday) ?? startToday
        let eligible = ParentTipCatalog.all.filter { tip in
            guard tip.applies(at: context.ageMonths) else { return false }
            return !scoped.contains { item in
                guard item.tipID == tip.id else { return false }
                let dismissedToday = item.dismissedAt.map { calendar.isDate($0, inSameDayAs: date) } ?? false
                let shownOnEarlierCooldownDay = item.lastShownAt.map { $0 >= cutoff && $0 < startToday } ?? false
                return dismissedToday || shownOnEarlierCooldownDay
            }
        }
        guard !eligible.isEmpty else { return nil }
        let followUp = eligible.filter { $0.activityID.map(context.triedActivityIDs.contains) == true }
        let milestone = eligible.filter { $0.milestoneID.map(context.inProgressMilestoneIDs.contains) == true }
        let recent = eligible.filter { (context.hasRecentMemory || !context.recentMomentTypes.isEmpty) && ($0.category == .memories || $0.category == .connection) }
        let candidates = !followUp.isEmpty ? followUp : (!milestone.isEmpty ? milestone : (!recent.isEmpty ? recent : eligible))
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let key = "\(context.babyID)|\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)|\(context.fingerprint)"
        let tip = candidates[stableIndex(key, count: candidates.count)]
        let reason: String
        if context.hasDiagnosedCondition { reason = String(localized: "Chosen for the current age range. Adapt it with your child’s clinician if helpful.") }
        else if followUp.contains(tip) { reason = String(localized: "A gentle follow-up to an activity marked tried.") }
        else if milestone.contains(tip) { reason = String(localized: "An optional way to explore a skill currently emerging.") }
        else if recent.contains(tip) { reason = String(localized: "Inspired by a recent moment you logged—without reading private notes.") }
        else { reason = String(localized: "Chosen for your child’s current age range.") }
        return ParentTipRecommendation(tip: tip, reason: reason)
    }
    private static func stableIndex(_ value: String, count: Int) -> Int { var hash: UInt64 = 1469598103934665603; for byte in value.utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }; return Int(hash % UInt64(count)) }
}

@MainActor enum TipInteractionStore {
    static func record(_ action: Action, tipID: String, baby: Baby, in context: ModelContext, at date: Date = .now) throws {
        let babyID = baby.id; let descriptor = FetchDescriptor<TipInteraction>(predicate: #Predicate { $0.babyID == babyID && $0.tipID == tipID })
        let item = try context.fetch(descriptor).first ?? TipInteraction(baby: baby, tipID: tipID)
        if item.modelContext == nil { baby.tipInteractions.append(item) }
        switch action { case .shown: item.lastShownAt = date; case .dismiss: item.dismissedAt = date; case .save: item.savedAt = item.savedAt == nil ? date : nil; case .tried: item.triedAt = date }
        item.updatedAt = date; try context.save()
    }
    enum Action { case shown, dismiss, save, tried }
}
