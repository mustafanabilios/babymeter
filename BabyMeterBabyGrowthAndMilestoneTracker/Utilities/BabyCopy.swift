import Foundation

/// Small, warm copy helpers so wording stays consistent (and gendered correctly) app-wide.
extension Baby {
    var subjectPronoun: String { sex == "male" ? "he" : "she" }
    var possessivePronoun: String { sex == "male" ? "his" : "her" }
    var placeholderSymbolName: String { sex == "male" ? "figure.child" : "figure.child.circle.fill" }

    /// Completed months and leftover days, for the hero age badge.
    var ageBadgeParts: (months: Int, days: Int) {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: dateOfBirth, to: .now)
        let months = max(0, (components.year ?? 0) * 12 + (components.month ?? 0))
        return (months, max(0, components.day ?? 0))
    }
}

enum BabyCopy {
    static func greeting(for date: Date = .now) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: return "Good morning, Mom"
        case 12..<17: return "Good afternoon, Mom"
        case 17..<22: return "Good evening, Mom"
        default: return "Hi, Mom"
        }
    }

    /// Reassuring headline for the "At a Glance" ring, tuned to how much has been logged.
    static func glanceHeadline(for baby: Baby, summary: MilestoneProgressSummary) -> String {
        guard summary.hasMilestonesDue else { return "\(baby.name) is brand new here 💚" }
        switch summary.percent {
        case 80...100: return "\(baby.name) is developing beautifully 💚"
        case 50..<80: return "\(baby.name) is coming along lovely 💚"
        case 20..<50: return "\(baby.name) is finding \(baby.possessivePronoun) own pace 💚"
        default: return "\(baby.name)'s journey is just starting 💚"
        }
    }

    static func glanceCaption(for baby: Baby, summary: MilestoneProgressSummary) -> String {
        guard summary.hasMilestonesDue else {
            return "First milestones show up in the coming weeks"
        }
        return "\(summary.percent)% of milestones logged for \(baby.possessivePronoun) age"
    }

    /// Gentle daily encouragement — rotates by day so it feels alive without ever nagging.
    static func encouragement(for baby: Baby, on date: Date = .now) -> String {
        let lines = [
            "Every moment you spend with \(baby.name) helps \(baby.subjectPronoun == "he" ? "him" : "her") grow.",
            "\(baby.name) learns the world by watching you — you're \(baby.possessivePronoun) favourite place.",
            "Babies grow at their own pace. Yours is doing just fine.",
            "The little things you do today are the ones \(baby.name) will carry forever.",
            "Rest counts as caregiving too. Be gentle with yourself today."
        ]
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return lines[day % lines.count]
    }
}
