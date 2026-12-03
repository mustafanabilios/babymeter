import SwiftData
import Foundation

/// A keepsake moment. New fields have inline defaults so stores created by older releases migrate safely.
@Model
final class PhotoMemory {
    var id: UUID = UUID()
    /// Legacy embedded image. Kept indefinitely for records created before file-backed storage.
    var photoData: Data = Data()
    var note: String?
    var aiSuggestedCaption: String?
    var ageAtMoment: String = ""
    var date: Date = Date.now

    var babyID: UUID? = nil
    var title: String? = nil
    var photoFilename: String? = nil
    /// Encoded shared media list. Legacy photoFilename/photoData remain readable indefinitely.
    var mediaAttachmentsData: Data = Data()
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var tags: [String] = []
    var isFavorite: Bool = false

    init(id: UUID = UUID(), photoData: Data = Data(), note: String? = nil,
         aiSuggestedCaption: String? = nil, ageAtMoment: String, date: Date = .now,
         babyID: UUID? = nil, title: String? = nil, photoFilename: String? = nil,
         createdAt: Date = .now, updatedAt: Date = .now, tags: [String] = [], isFavorite: Bool = false) {
        self.id = id; self.photoData = photoData; self.note = note
        self.aiSuggestedCaption = aiSuggestedCaption; self.ageAtMoment = ageAtMoment; self.date = date
        self.babyID = babyID; self.title = title; self.photoFilename = photoFilename
        self.createdAt = createdAt; self.updatedAt = updatedAt; self.tags = tags; self.isFavorite = isFavorite
    }
}
