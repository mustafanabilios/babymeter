import Foundation
import SwiftData

@MainActor
@Observable final class TimelineMigrationCoordinator {
    private(set) var errorMessage: String?
    private(set) var isRunning = false

    func dismissError() { errorMessage = nil }

    func migrate(baby: Baby, context: ModelContext) {
        guard !isRunning else { return }
        isRunning = true; defer { isRunning = false }
        do {
            let existing = try context.fetch(FetchDescriptor<TimelineMoment>())
            var keys = Set(existing.map { "\($0.babyID)|\($0.sourceRaw)|\($0.sourceRecordID)" })
            func add(_ item: TimelineMoment) {
                let key = "\(item.babyID)|\(item.sourceRaw)|\(item.sourceRecordID)"
                guard !keys.contains(key) else { return }; keys.insert(key); context.insert(item)
            }
            let linkedMemoryIDs = Set(baby.dailyCheckIns.compactMap(\.linkedMemoryID))
            for value in baby.photoMemories where !linkedMemoryIDs.contains(value.id) {
                let owner = value.babyID ?? baby.id
                guard owner == baby.id else { continue }
                let item = TimelineMoment(babyID: owner, kind: .moment, source: .photoMemory, sourceRecordID: value.id.uuidString, date: value.date, title: value.title ?? "Photo memory", text: value.note ?? "", tags: value.tags, isFavorite: value.isFavorite, photoFilename: value.photoFilename, legacyPhotoData: value.photoData, age: .make(birthDate: baby.dateOfBirth, momentDate: value.date)); item.linkedRecordID = value.id; add(item)
            }
            let babyID = baby.id
            let diaries = try context.fetch(FetchDescriptor<DiaryEntry>(predicate: #Predicate { $0.babyID == babyID }))
            for value in diaries { let item = TimelineMoment(babyID: baby.id, kind: .diary, source: .diaryEntry, sourceRecordID: value.id.uuidString, date: value.date, title: value.title, text: value.body, tags: value.tags, isFavorite: value.isFavorite, photoFilename: value.photoFilename, age: .make(birthDate: baby.dateOfBirth, momentDate: value.date)); item.linkedRecordID = value.id; add(item) }
            for value in baby.dailyCheckIns { let item = TimelineMoment(babyID: baby.id, kind: .checkIn, source: .dailyCheckIn, sourceRecordID: value.id.uuidString, date: value.localDay, title: value.prompt, text: value.note, tags: value.momentTypes, photoFilename: value.photoFilename, age: .make(birthDate: baby.dateOfBirth, momentDate: value.localDay)); item.linkedRecordID = value.id; add(item) }
            for value in baby.milestoneEvents where MilestoneSeedData.all.contains(where: { $0.id == value.milestoneId }) { let catalog = MilestoneSeedData.all.first { $0.id == value.milestoneId }; let item = TimelineMoment(babyID: baby.id, kind: .milestone, source: .milestoneEvent, sourceRecordID: value.id.uuidString, date: value.achievedDate, title: catalog?.description ?? "Milestone", text: value.note ?? "", age: .make(birthDate: baby.dateOfBirth, momentDate: value.achievedDate)); item.milestoneID = value.milestoneId; item.linkedRecordID = value.id; add(item) }
            for value in baby.nurseChatMessages { let item = TimelineMoment(babyID: baby.id, kind: .guidance, source: .nurseGuidance, sourceRecordID: value.id.uuidString, date: value.date, title: value.question, text: value.answer, age: .make(birthDate: baby.dateOfBirth, momentDate: value.date)); item.guidanceID = value.id; item.linkedRecordID = value.id; add(item) }
            try context.save(); errorMessage = nil
        } catch { errorMessage = "Your earlier moments are still safe. Some could not be added to Timeline. Tap Retry." }
    }
}
