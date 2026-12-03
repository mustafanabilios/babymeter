import Foundation
import SwiftData

/// A parent-authored daily snapshot. Inline defaults keep existing SwiftData stores migratable.
@Model
final class DailyCheckIn {
    var id: UUID = UUID()
    var babyID: UUID = UUID()
    /// Start of the day in the calendar/time zone in use when the record was created.
    var localDay: Date = Date.now
    /// Stable local-calendar identity. Empty only on records migrated from the original schema.
    var calendarDayKey: String = ""
    var promptID: String = ""
    var prompt: String = ""
    var note: String = ""
    var momentTypes: [String] = []
    var photoFilename: String? = nil
    var mediaAttachmentsData: Data = Data()
    var linkedMemoryID: UUID? = nil
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var baby: Baby? = nil

    init(id: UUID = UUID(), baby: Baby, localDay: Date, promptID: String = "", prompt: String,
         calendarDayKey: String = "", note: String = "", momentTypes: [String] = [], photoFilename: String? = nil,
         linkedMemoryID: UUID? = nil, createdAt: Date = .now, updatedAt: Date = .now) {
        self.id = id; self.baby = baby; self.babyID = baby.id; self.localDay = localDay
        self.calendarDayKey = calendarDayKey; self.promptID = promptID; self.prompt = prompt; self.note = note
        self.momentTypes = momentTypes; self.photoFilename = photoFilename; self.linkedMemoryID = linkedMemoryID
        self.createdAt = createdAt; self.updatedAt = updatedAt
    }
}
