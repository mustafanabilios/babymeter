import Foundation

/// Resolves catalog and stored keys into localized, safe presentation text.
/// Raw values remain unchanged for persistence, filtering, and analytics.
enum UserFacingLabel {
    private static let explicit: [String: String] = [
        "activity.age.newborn": "Newborn",
        "activity.age.early": "Early months",
        "activity.age.sitter": "Sitting stage",
        "activity.age.mobile": "On the move",
        "activity.domain.communication": "Communication",
        "activity.domain.movement": "Movement",
        "activity.domain.fineMotor": "Fine motor",
        "activity.domain.socialEmotional": "Social & emotional",
        "activity.filter.all": "All activities",
        "activity.filter.movement": "Movement",
        "activity.filter.communication": "Communication",
        "activity.filter.fineMotor": "Fine motor",
        "activity.filter.socialEmotional": "Social & emotional",
        "ask.context.age": "Baby’s age",
        "ask.context.recentMilestones": "Recent milestones",
        "ask.context.recentActivities": "Recent activities",
        "ask.context.recentMemories": "Recent memories",
        "ask.context.recentSavedMoments": "Recent saved moments",
        "ask.context.relevantActivityHistory": "Relevant activity history",
        "milestone.status.logged": "Logged",
        "milestone.status.achieved": "Logged",
        "milestone.status.emerging": "Emerging",
        "milestone.status.comingUp": "Coming up",
        "milestone.status.notLogged": "Not logged",
        "milestone.status.upcoming": "Coming up",
        "milestone.domain.socialEmotional": "Social & emotional",
        "timeline.filter.all": "All",
        "timeline.filter.moments": "Moments",
        "timeline.filter.diary": "Diary",
        "timeline.filter.checkIns": "Check-ins",
        "timeline.filter.milestones": "Milestones",
        "timeline.filter.guidance": "Guidance",
        "timeline.order.newest": "Newest",
        "timeline.order.oldest": "Oldest",
        "milestone.log.fromLibrary": "From library",
        "milestone.log.custom": "Custom event",
        "memory.category.photos": "With photos",
        "memory.category.thisMonth": "This month"
    ]

    static func resolve(
        _ key: String,
        fallback: String? = nil,
        context: String? = nil,
        bundle: Bundle = .main
    ) -> String {
        let normalized = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return safeFallback(fallback, context: context) }

        let localized = bundle.localizedString(forKey: normalized, value: nil, table: nil)
        if localized != normalized, !looksLikeInternalKey(localized) { return localized }
        if let mapped = explicit[normalized] { return mapped }
        if let fallback, !fallback.isEmpty, !looksLikeInternalKey(fallback) { return fallback }

        let component = normalized.split(separator: ".").last.map(String.init) ?? normalized
        let humanized = humanize(component)
        return humanized.isEmpty ? safeFallback(fallback, context: context) : humanized
    }

    static func humanize(_ value: String) -> String {
        let finalComponent = value.split(separator: ".").last.map(String.init) ?? value
        let separated = finalComponent
            .replacingOccurrences(of: "([a-z0-9])([A-Z])", with: "$1 $2", options: .regularExpression)
            .replacingOccurrences(of: "[_-]+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !separated.isEmpty else { return "" }
        return separated.prefix(1).uppercased() + separated.dropFirst()
    }

    private static func looksLikeInternalKey(_ value: String) -> Bool {
        value.range(of: #"^[a-z][a-z0-9_-]*(\.[a-z][a-zA-Z0-9_-]*)+$"#, options: .regularExpression) != nil
    }

    private static func safeFallback(_ fallback: String?, context: String?) -> String {
        if let fallback, !fallback.isEmpty {
            let value = humanize(fallback)
            if !value.isEmpty { return value }
        }
        if let context, !context.isEmpty {
            let value = humanize(context)
            if !value.isEmpty { return value }
        }
        return "Details"
    }
}
