import SwiftData
import Foundation

@Model
final class GrowthStorySnapshot {
    var id: UUID
    var monthIndex: Int // 0 = birth month, 1 = month 1, etc.
    var photoData: Data?
    var caption: String?
    var generatedDate: Date

    init(
        id: UUID = UUID(),
        monthIndex: Int,
        photoData: Data? = nil,
        caption: String? = nil,
        generatedDate: Date = .now
    ) {
        self.id = id
        self.monthIndex = monthIndex
        self.photoData = photoData
        self.caption = caption
        self.generatedDate = generatedDate
    }
}
