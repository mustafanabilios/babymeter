import Foundation
import SwiftData
import UIKit

enum DiarySort: String, CaseIterable, Identifiable {
    case newest, oldest
    var id: String { rawValue }
    var label: String { self == .newest ? String(localized: "Newest first") : String(localized: "Oldest first") }
}

enum DiaryHomeFilter: String, CaseIterable, Identifiable {
    case all, thisWeek, thisMonth, firsts, funny, favorites
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: String(localized: "All")
        case .thisWeek: String(localized: "This week")
        case .thisMonth: String(localized: "This month")
        case .firsts: String(localized: "Firsts")
        case .funny: String(localized: "Funny moments")
        case .favorites: String(localized: "Favorites")
        }
    }
}

struct DiaryFilter {
    var search = ""
    var favoritesOnly = false
    var tag: String?
    var startDate: Date?
    var endDate: Date?
}

enum DiaryStore {
    static func validationMessage(title: String, body: String) -> String? {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return String(localized: "Please add a title for this memory.") }
        if body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return String(localized: "Please write a little about this memory.") }
        if title.count > 120 { return String(localized: "Keep the title under 120 characters.") }
        if body.count > 10_000 { return String(localized: "Keep the story under 10,000 characters.") }
        return nil
    }

    static func filter(for selection: DiaryHomeFilter, search: String, now: Date = .now, calendar: Calendar = .current) -> DiaryFilter {
        var result = DiaryFilter(search: search)
        switch selection {
        case .all: break
        case .thisWeek: result.startDate = calendar.dateInterval(of: .weekOfYear, for: now)?.start
        case .thisMonth: result.startDate = calendar.dateInterval(of: .month, for: now)?.start
        case .firsts: result.tag = "Firsts"
        case .funny: result.tag = "Funny moments"
        case .favorites: result.favoritesOnly = true
        }
        return result
    }

    @MainActor
    static func delete(_ entry: DiaryEntry, from context: ModelContext) throws {
        context.delete(entry)
        try context.save()
    }

    static func filtered(_ entries: [DiaryEntry], babyID: UUID, filter: DiaryFilter, sort: DiarySort) -> [DiaryEntry] {
        let needle = filter.search.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { entry in
            entry.babyID == babyID && (!filter.favoritesOnly || entry.isFavorite) &&
            (filter.tag == nil || entry.tags.contains { $0.localizedCaseInsensitiveCompare(filter.tag!) == .orderedSame }) &&
            (filter.startDate == nil || entry.date >= filter.startDate!) &&
            (filter.endDate == nil || entry.date <= filter.endDate!) &&
            (needle.isEmpty || [entry.title, entry.body, entry.tags.joined(separator: " "), entry.date.formatted(date: .long, time: .omitted)].contains { $0.localizedCaseInsensitiveContains(needle) })
        }.sorted { lhs, rhs in
            if lhs.date != rhs.date { return sort == .newest ? lhs.date > rhs.date : lhs.date < rhs.date }
            if lhs.createdAt != rhs.createdAt { return sort == .newest ? lhs.createdAt > rhs.createdAt : lhs.createdAt < rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }
}

actor DiaryPhotoStore {
    static let shared = DiaryPhotoStore()
    private var directory: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("DiaryPhotos", isDirectory: true) }
    func save(_ data: Data, replacing old: String? = nil) throws -> String {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let filename = UUID().uuidString + ".jpg"
        guard let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.86) else { throw CocoaError(.fileReadCorruptFile) }
        try jpeg.write(to: directory.appendingPathComponent(filename), options: .atomic)
        if let old { try? FileManager.default.removeItem(at: directory.appendingPathComponent(old)) }
        return filename
    }
    func data(named filename: String?) -> Data? { guard let filename else { return nil }; return try? Data(contentsOf: directory.appendingPathComponent(filename)) }
    func delete(_ filename: String?) { guard let filename else { return }; try? FileManager.default.removeItem(at: directory.appendingPathComponent(filename)) }
}
