import Foundation
import SwiftData

/// Deliberately coarse, local-only context. It can contain age and bundled catalog
/// identifiers, but never identity, dates, user-entered text, questions, or media.
struct BabyGuidanceContext: Equatable, Sendable {
    let ageMonths: Double
    var recentMilestoneIDs: [String] = []
    var recentSavedMomentKinds: [String] = []
    var relevantActivityIDs: [String] = []
    var includedCategories: Set<ContextCategory>
}

enum ContextCategory: String, CaseIterable, Identifiable, Sendable {
    case age
    case recentMilestones
    case recentSavedMoments
    case relevantActivityHistory
    var id: String { rawValue }
    var title: String { UserFacingLabel.resolve("ask.context.\(rawValue)", context: "Ask context") }
}

enum GuidanceKind: Equatable, Sendable { case answer, unsupported, urgent, missingContext }
struct GuidanceResponse: Equatable, Sendable {
    let kind: GuidanceKind
    let shortAnswer: String
    let whyItMayFit: String?
    let whatToNotice: String?
    let whatToTry: String?
    let whenToContactProfessional: String?
    let source: String?
    let domain: String?
}

@MainActor protocol BabyContextProviding {
    func context(for baby: Baby, including: Set<ContextCategory>) -> BabyGuidanceContext
}
protocol GuidanceProviding: Sendable {
    func guidance(for question: String, context: BabyGuidanceContext) async throws -> GuidanceResponse
}
@MainActor protocol TimelineWriting {
    func saveGuidance(question: String, response: GuidanceResponse, for baby: Baby) throws
}
protocol ActivityProviding { func activity(for babyID: UUID, ageMonths: Double, on date: Date) -> Activity? }
protocol AnalyticsTracking { func track(_ event: String, properties: [String: String]) }

enum AnalyticsEvent {
    static let allowed: Set<String> = [
        "today_viewed", "ask_started", "ask_submitted", "guidance_received",
        "guidance_saved_to_timeline", "activity_opened_from_today", "moment_started_from_today",
        "first_session_activation_completed", "timeline_viewed", "add_moment_started", "moment_saved",
        "moment_edited", "moment_deleted", "moment_favorited", "timeline_search_used",
        "growth_story_opened", "export_started", "export_completed"
    ]
}

struct LocalBabyContextProvider: BabyContextProviding {
    func context(for baby: Baby, including categories: Set<ContextCategory>) -> BabyGuidanceContext {
        let knownMilestones = Set(MilestoneSeedData.all.map(\.id))
        let milestoneIDs = categories.contains(.recentMilestones)
            ? baby.milestoneEvents.compactMap { knownMilestones.contains($0.milestoneId) ? $0.milestoneId : nil }.suffix(5) : []
        var momentKinds: [String] = []
        if categories.contains(.recentSavedMoments) {
            if !baby.photoMemories.isEmpty { momentKinds.append("photo_memory") }
            if !baby.dailyCheckIns.isEmpty { momentKinds.append("daily_check_in") }
            if !baby.nurseChatMessages.isEmpty { momentKinds.append("saved_guidance") }
        }
        return BabyGuidanceContext(
            ageMonths: categories.contains(.age) ? AgeFormatter.ageInMonths(for: baby.dateOfBirth) : 0,
            recentMilestoneIDs: Array(milestoneIDs), recentSavedMomentKinds: momentKinds,
            relevantActivityIDs: [], includedCategories: categories
        )
    }
}

struct LocalGuidanceProvider: GuidanceProviding {
    func guidance(for question: String, context: BabyGuidanceContext) async throws -> GuidanceResponse {
        guard context.includedCategories.contains(.age) else {
            return .init(kind: .missingContext, shortAnswer: String(localized: "ask.missing_context"), whyItMayFit: nil, whatToNotice: nil, whatToTry: nil, whenToContactProfessional: nil, source: nil, domain: nil)
        }
        try await Task.sleep(for: .milliseconds(250))
        let lower = question.lowercased()
        let urgent = ["emergency", "can't breathe", "cannot breathe", "not breathing", "seizure", "unresponsive", "bleeding heavily"].contains(where: lower.contains)
        if urgent {
            return .init(kind: .urgent, shortAnswer: "This may need urgent help. Contact local emergency services now.", whyItMayFit: nil, whatToNotice: "Notice breathing, responsiveness, and any rapid change while help is on the way.", whatToTry: "Stay with your baby and follow the emergency operator’s instructions.", whenToContactProfessional: "Contact local emergency services now.", source: nil, domain: nil)
        }
        let reply = NurseEngine.answer(for: question, babyName: "your baby", ageMonths: context.ageMonths)
        guard let domain = reply.domain else {
            return .init(kind: .unsupported, shortAnswer: "I can’t answer that safely from the guidance bundled in this app.", whyItMayFit: nil, whatToNotice: "Write down what you noticed and when it began.", whatToTry: "Try asking about development, movement, communication, growth, feeding, teething, hearing, or vision.", whenToContactProfessional: "If you are concerned, contact your baby’s pediatrician. For urgent concerns, use local emergency services.", source: nil, domain: nil)
        }
        return .init(kind: .answer, shortAnswer: reply.answer,
                     whyItMayFit: "This guidance is matched to your baby’s age and the topic you asked about.",
                     whatToNotice: "Look for changes over time and notice your baby’s cues without comparing day by day.",
                     whatToTry: "Offer a calm chance to practice during everyday play, and stop when your baby needs a break.",
                     whenToContactProfessional: nil,
                     source: Milestone.Domain.allCases.map(\.rawValue).contains(domain) ? "Nelson Essentials of Pediatrics — bundled milestone data" : nil,
                     domain: domain)
    }
}

@MainActor struct LocalTimelineWriter: TimelineWriting {
    let context: ModelContext
    func saveGuidance(question: String, response: GuidanceResponse, for baby: Baby) throws {
        if let message = baby.nurseChatMessages.first(where: { $0.question == question && $0.answer == response.shortAnswer }) {
            let messageID = message.id.uuidString
            let babyID = baby.id
            let existing = try context.fetch(FetchDescriptor<TimelineMoment>(predicate: #Predicate { $0.babyID == babyID && $0.sourceRecordID == messageID }))
            guard existing.isEmpty else { return }
            let item = TimelineMoment(babyID: baby.id, kind: .guidance, source: .nurseGuidance, sourceRecordID: messageID, date: message.date, title: question, text: response.shortAnswer, age: .make(birthDate: baby.dateOfBirth, momentDate: message.date))
            item.guidanceID = message.id; item.linkedRecordID = message.id; context.insert(item); try context.save(); return
        }
        let message = NurseChatMessage(question: question, answer: response.shortAnswer, matchedDomain: response.domain)
        baby.nurseChatMessages.append(message)
        let item = TimelineMoment(babyID: baby.id, kind: .guidance, source: .nurseGuidance, sourceRecordID: message.id.uuidString, date: message.date, title: question, text: response.shortAnswer, age: .make(birthDate: baby.dateOfBirth, momentDate: message.date))
        item.guidanceID = message.id; item.linkedRecordID = message.id; context.insert(item)
        try context.save()
    }
}

struct LocalActivityProvider: ActivityProviding {
    func activity(for babyID: UUID, ageMonths: Double, on date: Date) -> Activity? {
        let choices = ActivityCatalog.activities(band: .band(for: ageMonths))
        guard !choices.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        let seed = babyID.uuidString.unicodeScalars.reduce(day) { $0 &+ Int($1.value) }
        return choices[abs(seed) % choices.count]
    }
}

struct LocalAnalyticsTracker: AnalyticsTracking {
    func track(_ event: String, properties: [String: String] = [:]) {
        guard AnalyticsEvent.allowed.contains(event) else { return }
        let safeKinds = Set(TimelineMomentKind.allCases.map(\.rawValue))
        let isSafeKind = properties.count == 1 && properties["kind"].map(safeKinds.contains) == true
        guard properties.isEmpty || isSafeKind else { return }
        // Local no-op by design. Only an allowlisted kind may accompany an event.
    }
}
