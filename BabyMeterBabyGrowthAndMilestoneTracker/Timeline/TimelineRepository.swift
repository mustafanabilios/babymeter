import Foundation
import SwiftData

enum TimelineFilter: String, CaseIterable, Identifiable {
    case all = "All", moments = "Moments", milestones = "Milestones", activities = "Activities", diary = "Diary", checkIns = "Check-ins", guidance = "Guidance", favorites = "Favorites"
    var id: String { rawValue }
    var title: String { UserFacingLabel.resolve("timeline.filter.\(rawValue)", context: "timeline filter") }
    func includes(_ moment: TimelineMoment) -> Bool {
        switch self {
        case .all: true
        case .moments: moment.kind == .moment
        case .milestones: moment.kind == .milestone
        case .activities: moment.kind == .activity
        case .diary: moment.kind == .diary
        case .checkIns: moment.kind == .checkIn
        case .guidance: moment.kind == .guidance
        case .favorites: moment.isFavorite
        }
    }
}

enum TimelineOrder: String, CaseIterable, Identifiable {
    case newest, oldest
    var id: String { rawValue }
    var title: String { UserFacingLabel.resolve("timeline.order.\(rawValue)", context: "timeline order") }
}

@MainActor
struct TimelineRepository {
    let context: ModelContext

    func moments(babyID: UUID, filter: TimelineFilter = .all, search: String = "", order: TimelineOrder = .newest) throws -> [TimelineMoment] {
        let descriptor = FetchDescriptor<TimelineMoment>(predicate: #Predicate { $0.babyID == babyID })
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return try context.fetch(descriptor).filter { item in
            guard !item.isHidden, filter.includes(item) else { return false }
            guard !query.isEmpty else { return true }
            var values = [item.title, item.text, item.tags.joined(separator: " ")]
            if let id = item.milestoneID, let milestone = MilestoneSeedData.all.first(where: { $0.id == id }) { values.append(milestone.description) }
            if let id = item.activityID, let activity = ActivityCatalog.all.first(where: { $0.id == id }) { values.append(activity.title) }
            return values.contains { $0.localizedCaseInsensitiveContains(query) }
        }.sorted { order == .newest ? $0.date > $1.date : $0.date < $1.date }
    }

    @discardableResult func create(baby: Baby, kind: TimelineMomentKind, date: Date, title: String, text: String, tags: [String], photoFilename: String? = nil) throws -> TimelineMoment {
        let item = TimelineMoment(babyID: baby.id, kind: kind, date: date, title: title, text: text, tags: tags, photoFilename: photoFilename, age: .make(birthDate: baby.dateOfBirth, momentDate: date))
        context.insert(item); try context.save(); return item
    }

    func deleteProjection(_ moment: TimelineMoment) throws {
        if moment.source == .timeline { context.delete(moment) } else { moment.isHidden = true; moment.updatedAt = .now }
        try context.save()
    }
}
