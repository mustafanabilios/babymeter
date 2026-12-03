import Foundation

/// Where a single milestone sits in a baby's journey.
enum MilestoneStatus: Equatable {
    case achieved(Date)
    /// Inside the typical window for the baby's current age, not logged yet.
    case inProgress
    /// The typical window has passed and it isn't logged — shown neutrally, never as a failure.
    case notLoggedYet
    case upcoming

    var isAchieved: Bool {
        if case .achieved = self { return true }
        return false
    }

    var isStillToCome: Bool { !isAchieved }
}

struct MilestoneProgressItem: Identifiable, Equatable {
    let milestone: Milestone
    let status: MilestoneStatus

    var id: String { milestone.id }
}

struct MilestoneProgressSummary: Equatable {
    let achievedCount: Int
    let dueCount: Int

    /// Share of age-appropriate milestones logged so far (0–100).
    var percent: Int {
        guard dueCount > 0 else { return 0 }
        let ratio = Double(achievedCount) / Double(dueCount)
        return min(100, max(0, Int((ratio * 100).rounded())))
    }

    /// False for brand-new babies who have no milestones due yet.
    var hasMilestonesDue: Bool { dueCount > 0 }
}

/// Turns the bundled milestone table plus a baby's logged events into progress data.
/// All numbers come from `MilestoneSeedData` — nothing here invents ages or thresholds.
enum MilestoneProgress {
    /// How long after the typical age a milestone still counts as "emerging".
    private static let emergingWindowMonths: Double = 2.0

    /// How far into the future the timeline looks ahead.
    private static let horizonMonths: Double = 12.0

    static func achievedDates(from events: [MilestoneEvent]) -> [String: Date] {
        events.reduce(into: [String: Date]()) { result, event in
            if let existing = result[event.milestoneId] {
                result[event.milestoneId] = min(existing, event.achievedDate)
            } else {
                result[event.milestoneId] = event.achievedDate
            }
        }
    }

    static func items(ageMonths: Double, events: [MilestoneEvent]) -> [MilestoneProgressItem] {
        let achieved = achievedDates(from: events)
        let horizon = ageMonths + horizonMonths
        return MilestoneSeedData.all
            .filter { $0.ageMonths <= horizon }
            .sorted { $0.ageMonths < $1.ageMonths }
            .map { milestone in
                MilestoneProgressItem(
                    milestone: milestone,
                    status: status(for: milestone, ageMonths: ageMonths, achievedDates: achieved)
                )
            }
    }

    static func status(for milestone: Milestone, ageMonths: Double, achievedDates: [String: Date]) -> MilestoneStatus {
        if let date = achievedDates[milestone.id] { return .achieved(date) }
        if milestone.ageMonths > ageMonths { return .upcoming }
        if ageMonths - milestone.ageMonths <= emergingWindowMonths { return .inProgress }
        return .notLoggedYet
    }

    static func status(for milestone: Milestone, baby: Baby, referenceDate: Date = .now) -> MilestoneStatus {
        status(
            for: milestone,
            ageMonths: AgeFormatter.ageInMonths(for: baby.dateOfBirth, on: referenceDate),
            achievedDates: achievedDates(from: baby.milestoneEvents)
        )
    }

    static func summary(ageMonths: Double, events: [MilestoneEvent]) -> MilestoneProgressSummary {
        let achieved = achievedDates(from: events)
        let due = MilestoneSeedData.all.filter { $0.ageMonths <= ageMonths }
        let achievedDue = due.filter { achieved[$0.id] != nil }
        return MilestoneProgressSummary(achievedCount: achievedDue.count, dueCount: due.count)
    }

    static func summary(for baby: Baby, referenceDate: Date = .now) -> MilestoneProgressSummary {
        summary(
            ageMonths: AgeFormatter.ageInMonths(for: baby.dateOfBirth, on: referenceDate),
            events: baby.milestoneEvents
        )
    }
}
