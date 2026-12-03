import SwiftData
import Foundation

@Model
final class MilestoneEvent {
    var id: UUID
    var milestoneId: String // matches Milestone.id from the static seed dataset
    var achievedDate: Date
    var note: String?
    var mediaAttachmentsData: Data = Data()

    init(
        id: UUID = UUID(),
        milestoneId: String,
        achievedDate: Date = .now,
        note: String? = nil
    ) {
        self.id = id
        self.milestoneId = milestoneId
        self.achievedDate = achievedDate
        self.note = note
    }
}
