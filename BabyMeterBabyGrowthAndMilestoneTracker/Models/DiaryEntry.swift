import Foundation
import SwiftData

@Model
final class DiaryEntry {
    var id: UUID = UUID()
    var babyID: UUID = UUID()
    var title: String = ""
    var body: String = ""
    var date: Date = Date.now
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var isFavorite: Bool = false
    var tagsStorage: String = ""
    var photoFilename: String?
    var mediaAttachmentsData: Data = Data()

    var tags: [String] {
        get { tagsStorage.split(separator: "\n").map(String.init) }
        set { tagsStorage = newValue.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.uniqued().joined(separator: "\n") }
    }

    init(id: UUID = UUID(), babyID: UUID, title: String, body: String = "", date: Date = .now, isFavorite: Bool = false, tags: [String] = [], photoFilename: String? = nil) {
        self.id = id; self.babyID = babyID; self.title = title; self.body = body; self.date = date
        self.createdAt = .now; self.updatedAt = .now; self.isFavorite = isFavorite
        self.tagsStorage = tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.uniqued().joined(separator: "\n")
        self.photoFilename = photoFilename
    }
}

private extension Array where Element == String {
    func uniqued() -> [String] { reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
}
