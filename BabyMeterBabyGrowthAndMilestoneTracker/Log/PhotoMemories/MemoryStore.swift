import Foundation
import UIKit
import ImageIO

enum MemoryCategory: String, CaseIterable {
    case all, photos, favorites, firsts, thisMonth
    var title: String { UserFacingLabel.resolve("memory.category.\(rawValue)", context: "memory category") }
}

struct MemoryFilter {
    var search = ""
    var category: MemoryCategory = .all
    var newestFirst = true
}

enum MemoryStore {
    static func scoped(_ memories: [PhotoMemory], babyID: UUID) -> [PhotoMemory] {
        // Callers pass the active baby's relationship. A nil ID is therefore a legacy
        // record owned by that baby; a nonmatching ID is never allowed to leak through.
        memories.filter { $0.babyID == nil || $0.babyID == babyID }
    }

    static func filtered(_ memories: [PhotoMemory], babyID: UUID, filter: MemoryFilter, now: Date = .now, calendar: Calendar = .current) -> [PhotoMemory] {
        let needle = filter.search.trimmingCharacters(in: .whitespacesAndNewlines)
        return scoped(memories, babyID: babyID).filter { memory in
            let categoryMatches: Bool
            switch filter.category {
            case .all: categoryMatches = true
            case .photos: categoryMatches = memory.photoFilename != nil || !memory.photoData.isEmpty
            case .favorites: categoryMatches = memory.isFavorite
            case .firsts: categoryMatches = memory.tags.contains { $0.localizedCaseInsensitiveCompare("Firsts") == .orderedSame }
            case .thisMonth: categoryMatches = calendar.isDate(memory.date, equalTo: now, toGranularity: .month)
            }
            let searchable = [memory.title ?? "", memory.note ?? "", memory.tags.joined(separator: " "),
                              memory.date.formatted(date: .long, time: .omitted), memory.date.formatted(date: .numeric, time: .omitted)]
            return categoryMatches &&
                (needle.isEmpty || searchable.contains { $0.localizedCaseInsensitiveContains(needle) })
        }.sorted {
            if $0.date != $1.date { return filter.newestFirst ? $0.date > $1.date : $0.date < $1.date }
            if $0.createdAt != $1.createdAt { return filter.newestFirst ? $0.createdAt > $1.createdAt : $0.createdAt < $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    static func isValid(note: String, hasPhoto: Bool) -> Bool {
        hasPhoto || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

actor MemoryPhotoStore {
    static let shared = MemoryPhotoStore()
    private var directory: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("MemoryPhotos", isDirectory: true) }
    func save(_ data: Data, replacing old: String? = nil) throws -> String {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.86) else { throw CocoaError(.fileReadCorruptFile) }
        let name = UUID().uuidString + ".jpg"
        try jpeg.write(to: directory.appendingPathComponent(name), options: .atomic)
        if let old { try? FileManager.default.removeItem(at: directory.appendingPathComponent(old)) }
        return name
    }
    func data(named name: String?) -> Data? { guard let name else { return nil }; return try? Data(contentsOf: directory.appendingPathComponent(name)) }
    func delete(_ name: String?) { guard let name else { return }; try? FileManager.default.removeItem(at: directory.appendingPathComponent(name)) }
    func thumbnail(named name: String?, legacy: Data, maxPixels: CGFloat = 700) -> UIImage? {
        let data = data(named: name) ?? (legacy.isEmpty ? nil : legacy)
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: maxPixels,
                       kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cg)
    }
}
