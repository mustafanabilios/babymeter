import Foundation

/// The small, privacy-conscious payload the app hands to its widgets through the App Group.
/// Photos travel as downscaled JPEG files next to this JSON, never inside it.
struct WidgetSnapshot: Codable, Equatable {
    var babyName: String
    var birthDate: Date
    var gestationalWeeks: Int
    var isGirl: Bool
    var language: String
    var headline: String
    var nextFirst: String?
    var firstsCount: Int
    var photoFiles: [String]
    var isPremium: Bool
    var updatedAt: Date

    static let appGroup = "group.com.superapp.babymeterbabygrowthandmilestonbf0d3"
    static let fileName = "widget-snapshot-v3.json"
    static let photoFolder = "widget-photos"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    static var photoFolderURL: URL? {
        containerURL?.appendingPathComponent(photoFolder, isDirectory: true)
    }

    static func load() -> WidgetSnapshot? {
        guard let url = containerURL?.appendingPathComponent(fileName),
              let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        guard let url = Self.containerURL?.appendingPathComponent(Self.fileName) else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func photoURL(at index: Int) -> URL? {
        guard !photoFiles.isEmpty, let folder = Self.photoFolderURL else { return nil }
        return folder.appendingPathComponent(photoFiles[index % photoFiles.count])
    }

    static let sample = WidgetSnapshot(
        babyName: "Mia",
        birthDate: Calendar.current.date(byAdding: .day, value: -108, to: .now) ?? .now,
        gestationalWeeks: 40,
        isGirl: true,
        language: "en",
        headline: "Laughing out loud",
        nextFirst: nil,
        firstsCount: 4,
        photoFiles: [],
        isPremium: true,
        updatedAt: .now
    )
}
