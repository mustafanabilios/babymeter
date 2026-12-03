import Foundation

enum GrowthStoryItemKind { case memory, milestone }
struct GrowthStoryItem: Identifiable {
    let id: String
    let date: Date
    let kind: GrowthStoryItemKind
    let title: String
    let detail: String?
    let memory: PhotoMemory?
    let photoFilename: String?
    let legacyPhotoData: Data
}
struct GrowthStoryChapter: Identifiable { let id: Int; let title: String; let items: [GrowthStoryItem] }
struct GrowthStory { let items: [GrowthStoryItem]; let chapters: [GrowthStoryChapter]; let memoryCount: Int; let milestoneCount: Int }

enum GrowthStoryBuilder {
    static func build(baby: Baby, moments: [TimelineMoment], migrationCompleted: Bool, calendar: Calendar = .current) -> GrowthStory {
        let scoped = moments.filter { $0.babyID == baby.id && ($0.kind == .moment || $0.kind == .milestone) }
        guard migrationCompleted || !scoped.isEmpty else { return build(baby: baby, calendar: calendar) }
        let items = scoped.compactMap { value -> GrowthStoryItem? in
            if value.kind == .milestone {
                guard let id = value.milestoneID, MilestoneSeedData.milestone(for: id) != nil else { return nil }
            }
            return GrowthStoryItem(id: "timeline-\(value.id)", date: value.date, kind: value.kind == .milestone ? .milestone : .memory,
                                   title: value.title, detail: value.text.isEmpty ? nil : value.text, memory: nil,
                                   photoFilename: value.photoFilename, legacyPhotoData: value.legacyPhotoData)
        }.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
        let grouped = Dictionary(grouping: items) { max(0, calendar.dateComponents([.month], from: baby.dateOfBirth, to: $0.date).month ?? 0) }
        let chapters = grouped.keys.sorted().map { month in GrowthStoryChapter(id: month, title: month == 0 ? String(localized: "Newborn days") : String(localized: "Month \(month)"), items: grouped[month]!) }
        return GrowthStory(items: items, chapters: chapters, memoryCount: items.filter { $0.kind == .memory }.count, milestoneCount: items.filter { $0.kind == .milestone }.count)
    }

    static func build(baby: Baby, calendar: Calendar = .current) -> GrowthStory {
        let memories = baby.photoMemories.filter { $0.babyID == nil || $0.babyID == baby.id }.map {
            GrowthStoryItem(id: "memory-\($0.id)", date: $0.date, kind: .memory,
                            title: $0.title ?? $0.ageAtMoment, detail: $0.note, memory: $0, photoFilename: $0.photoFilename, legacyPhotoData: $0.photoData)
        }
        // An event is the sole evidence that a milestone was achieved. Unknown seed IDs are omitted.
        let milestones = baby.milestoneEvents.compactMap { event -> GrowthStoryItem? in
            guard let seed = MilestoneSeedData.milestone(for: event.milestoneId) else { return nil }
            return GrowthStoryItem(id: "milestone-\(event.id)", date: event.achievedDate, kind: .milestone,
                                   title: seed.description, detail: event.note, memory: nil, photoFilename: nil, legacyPhotoData: Data())
        }
        let items = (memories + milestones).sorted { $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }
        let grouped = Dictionary(grouping: items) { max(0, calendar.dateComponents([.month], from: baby.dateOfBirth, to: $0.date).month ?? 0) }
        let chapters = grouped.keys.sorted().map { month in
            GrowthStoryChapter(id: month, title: month == 0 ? String(localized: "Newborn days") : String(localized: "Month \(month)"), items: grouped[month]!)
        }
        return GrowthStory(items: items, chapters: chapters, memoryCount: memories.count, milestoneCount: milestones.count)
    }
}
