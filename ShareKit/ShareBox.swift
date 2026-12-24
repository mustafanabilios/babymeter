import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Photos and videos shared to BabyMeter from Photos, WhatsApp or any other app.
//
// The share sheet runs outside the app and never touches the family's database: iCloud sync allows one owner of
// it, the app. So the sheet leaves what the parent chose in a folder both can reach (the App Group), and the app
// files it in Memories the next time it runs. `ShareContext` goes the other way: what the sheet needs to know.

/// What the app tells the share sheet: the babies, the firsts already saved, the language and the plan.
struct ShareContext: Codable, Equatable {
    struct BabyInfo: Codable, Equatable, Identifiable {
        var id: String
        var name: String
        var birth: Date
        /// Firsts that already have their photo.
        var firstsWithPhoto: [String]
        /// Photos left on the free plan. nil: no limit.
        var photosLeft: Int?
    }

    var babies: [BabyInfo]
    var current: String
    var language: String
    var isPremium: Bool
}

/// One thing handed over by the share sheet, waiting for the app.
struct SharedItem: Codable, Equatable {
    struct File: Codable, Equatable {
        var name: String
        var isVideo: Bool
    }

    var id: UUID
    var baby: String
    /// nil: an everyday moment. Otherwise a first's id, or "custom" with a title.
    var first: String?
    var customTitle: String?
    var note: String
    var date: Date
    var createdAt: Date
    var files: [File]
}

enum ShareBox {
    static let maxItems = 10

    private static let contextFile = "share-context-v1.json"
    private static let pendingFolder = "shared-pending"
    private static let itemFile = "item.json"

    private static var root: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetSnapshot.appGroup)
    }

    private static var pendingURL: URL? { root?.appendingPathComponent(pendingFolder, isDirectory: true) }

    // MARK: App → sheet

    static func saveContext(_ context: ShareContext) {
        guard let url = root?.appendingPathComponent(contextFile), let data = try? JSONEncoder().encode(context) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func loadContext() -> ShareContext? {
        guard let url = root?.appendingPathComponent(contextFile), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ShareContext.self, from: data)
    }

    static func clearContext() {
        if let url = root?.appendingPathComponent(contextFile) { try? FileManager.default.removeItem(at: url) }
    }

    // MARK: Sheet → app

    /// Copies the files and then makes the item visible in one step, so the app never sees half of one.
    static func leave(_ item: SharedItem, files: [URL]) throws {
        guard let pendingURL else { throw CocoaError(.fileNoSuchFile) }
        let fm = FileManager.default
        try fm.createDirectory(at: pendingURL, withIntermediateDirectories: true)
        let draft = pendingURL.appendingPathComponent("draft-" + item.id.uuidString, isDirectory: true)
        try? fm.removeItem(at: draft)
        do {
            try fm.createDirectory(at: draft, withIntermediateDirectories: true)
            for (file, url) in zip(item.files, files) { try fm.copyItem(at: url, to: draft.appendingPathComponent(file.name)) }
            try JSONEncoder().encode(item).write(to: draft.appendingPathComponent(itemFile), options: .atomic)
            try fm.moveItem(at: draft, to: pendingURL.appendingPathComponent(item.id.uuidString, isDirectory: true))
        } catch {
            try? fm.removeItem(at: draft)
            throw error
        }
    }

    /// Everything waiting, oldest first.
    static func waiting() -> [(item: SharedItem, folder: URL)] {
        guard let pendingURL,
              let folders = try? FileManager.default.contentsOfDirectory(at: pendingURL, includingPropertiesForKeys: nil) else { return [] }
        return folders.compactMap { folder -> (item: SharedItem, folder: URL)? in
            guard UUID(uuidString: folder.lastPathComponent) != nil,
                  let data = try? Data(contentsOf: folder.appendingPathComponent(itemFile)),
                  let item = try? JSONDecoder().decode(SharedItem.self, from: data) else { return nil }
            return (item, folder)
        }
        .sorted { $0.item.createdAt < $1.item.createdAt }
    }

    static func discard(_ folder: URL) { try? FileManager.default.removeItem(at: folder) }

    /// Copies interrupted a day ago or more (the sheet was closed by iOS half-way).
    static func sweep() {
        guard let pendingURL, let all = try? FileManager.default.contentsOfDirectory(at: pendingURL, includingPropertiesForKeys: [.creationDateKey]) else { return }
        for url in all where url.lastPathComponent.hasPrefix("draft-") {
            let made = (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
            if made < Date.now.addingTimeInterval(-86_400) { try? FileManager.default.removeItem(at: url) }
        }
    }
}

// MARK: - When it was taken

/// The day a photo or video was taken, from the file itself.
enum MediaDate {
    static func photo(_ data: Data) -> Date? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap(read)
    }

    static func photo(at url: URL) -> Date? {
        CGImageSourceCreateWithURL(url as CFURL, nil).flatMap(read)
    }

    static func video(at url: URL) async -> Date? {
        let asset = AVURLAsset(url: url)
        guard let item = try? await asset.load(.creationDate) else { return nil }
        return try? await item.load(.dateValue)
    }

    private static func read(_ source: CGImageSource) -> Date? {
        guard let all = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        let exif = all[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let tiff = all[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        guard let text = (exif?[kCGImagePropertyExifDateTimeOriginal] ?? exif?[kCGImagePropertyExifDateTimeDigitized] ?? tiff?[kCGImagePropertyTIFFDateTime]) as? String else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.date(from: text)
    }
}
