import SwiftUI

/// A chart-friendly, non-clinical bucket for a milestone's status.
/// Wording stays reassuring: nothing here is framed as "late" or "failed".
enum MilestoneStatusKind: String, CaseIterable, Identifiable {
    case achieved
    case emerging
    case notLogged
    case upcoming

    var id: String { rawValue }

    var title: String { UserFacingLabel.resolve("milestone.status.\(rawValue)", context: "milestone status") }

    var symbolName: String {
        switch self {
        case .achieved: return "checkmark.circle.fill"
        case .emerging: return "sparkles"
        case .notLogged: return "circle.dashed"
        case .upcoming: return "clock"
        }
    }

    func color(accent: Color) -> Color {
        switch self {
        case .achieved: return BMColor.sage
        case .emerging: return accent
        case .notLogged: return BMColor.textSecondary.opacity(0.55)
        case .upcoming: return BMColor.textSecondary.opacity(0.28)
        }
    }
}

extension MilestoneStatus {
    var kind: MilestoneStatusKind {
        switch self {
        case .achieved: return .achieved
        case .inProgress: return .emerging
        case .notLoggedYet: return .notLogged
        case .upcoming: return .upcoming
        }
    }
}

extension Milestone.Domain {
    /// Compact axis label so six developmental areas fit on an iPhone chart.
    var shortName: String {
        switch self {
        case .grossMotor: return "Motor"
        case .fineMotor: return "Hands"
        case .social: return "Social"
        case .language: return "Talking"
        case .hearing: return "Hearing"
        case .vision: return "Vision"
        }
    }
}

struct MilestoneStatusTally: Identifiable {
    let kind: MilestoneStatusKind
    let count: Int

    var id: String { kind.rawValue }
}

struct MilestoneDomainProgress: Identifiable {
    let domain: Milestone.Domain
    let achievedCount: Int
    let dueCount: Int
    let upcomingCount: Int

    var id: String { domain.rawValue }

    /// Age-appropriate milestones still waiting to be logged.
    var remainingCount: Int { max(0, dueCount - achievedCount) }

    var percent: Int {
        guard dueCount > 0 else { return 0 }
        return min(100, max(0, Int((Double(achievedCount) / Double(dueCount) * 100).rounded())))
    }

    var isDueYet: Bool { dueCount > 0 }
}

/// One dot on the milestone map: a single milestone placed by typical age and area.
struct MilestoneMapPoint: Identifiable {
    let id: String
    let domain: Milestone.Domain
    let ageMonths: Double
    let kind: MilestoneStatusKind
}

/// Derives chart-ready aggregates from `MilestoneProgress` items.
/// Every number traces back to `MilestoneSeedData` — nothing is invented here.
enum MilestoneProgressStats {
    static func tallies(_ items: [MilestoneProgressItem]) -> [MilestoneStatusTally] {
        MilestoneStatusKind.allCases.map { kind in
            MilestoneStatusTally(kind: kind, count: items.filter { $0.status.kind == kind }.count)
        }
    }

    static func domainBreakdown(_ items: [MilestoneProgressItem]) -> [MilestoneDomainProgress] {
        Milestone.Domain.allCases.map { domain in
            let inDomain = items.filter { $0.milestone.domain == domain }
            let achieved = inDomain.filter { $0.status.kind == .achieved }.count
            let upcoming = inDomain.filter { $0.status.kind == .upcoming }.count
            return MilestoneDomainProgress(
                domain: domain,
                achievedCount: achieved,
                dueCount: inDomain.count - upcoming,
                upcomingCount: upcoming
            )
        }
    }

    static func mapPoints(_ items: [MilestoneProgressItem]) -> [MilestoneMapPoint] {
        items.map { item in
            MilestoneMapPoint(
                id: item.milestone.id,
                domain: item.milestone.domain,
                ageMonths: item.milestone.ageMonths,
                kind: item.status.kind
            )
        }
    }

    /// The strongest area so far — used for a warm, specific compliment.
    static func brightestDomain(_ breakdown: [MilestoneDomainProgress]) -> MilestoneDomainProgress? {
        breakdown
            .filter { $0.achievedCount > 0 }
            .max { lhs, rhs in
                (lhs.percent, lhs.achievedCount) < (rhs.percent, rhs.achievedCount)
            }
    }
}
