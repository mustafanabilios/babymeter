import Foundation
import SwiftData

/// Keeps the optional Memories representation of a check-in synchronized without
/// owning persistence or photo-file deletion. The caller remains responsible for saving.
enum DailyCheckInMemoryLinker {
    @discardableResult
    @MainActor static func synchronize(
        checkIn: DailyCheckIn,
        baby: Baby,
        requested: Bool,
        in context: ModelContext
    ) -> PhotoMemory? {
        let linked = checkIn.linkedMemoryID.flatMap { id in
            baby.photoMemories.first { $0.id == id }
        }

        guard requested else {
            // Memories are keepsakes in their own right; unlinking never deletes one.
            checkIn.linkedMemoryID = nil
            return nil
        }

        var memory = linked
        if memory == nil {
            // A prompt alone is not parent-authored content. This also prevents a
            // stale/deleted link from silently recreating an empty memory.
            guard MemoryStore.isValid(note: checkIn.note, hasPhoto: checkIn.photoFilename != nil) else {
                checkIn.linkedMemoryID = nil
                return nil
            }
            let created = PhotoMemory(
                ageAtMoment: AgeFormatter.label(for: baby.dateOfBirth, on: checkIn.localDay),
                babyID: baby.id
            )
            baby.photoMemories.append(created)
            checkIn.linkedMemoryID = created.id
            memory = created
        }

        memory?.title = "Today’s Check-in"
        memory?.note = checkIn.note.isEmpty ? nil : checkIn.note
        memory?.date = checkIn.localDay
        memory?.photoFilename = checkIn.photoFilename
        memory?.updatedAt = .now
        memory?.tags = checkIn.momentTypes.compactMap(CheckInMoment.init(rawValue:)).map(\.title)
        return memory
    }
}
