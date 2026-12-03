import Foundation
import SwiftData

@MainActor enum ActivityStore {
    static func record(activityID: String, babyID: UUID, in context: ModelContext) throws -> ActivityRecord {
        let descriptor = FetchDescriptor<ActivityRecord>(predicate: #Predicate { $0.babyID == babyID && $0.activityID == activityID })
        if let existing = try context.fetch(descriptor).first { return existing }
        let record = ActivityRecord(babyID: babyID, activityID: activityID); context.insert(record); return record
    }
    static func setSaved(_ value: Bool, activityID: String, babyID: UUID, in context: ModelContext) throws {
        let item = try record(activityID: activityID, babyID: babyID, in: context); item.isSaved = value; item.updatedAt = .now; try context.save()
    }
    static func setTried(_ value: Bool, activityID: String, babyID: UUID, in context: ModelContext) throws {
        let item = try record(activityID: activityID, babyID: babyID, in: context); item.isTried = value; item.updatedAt = .now; try context.save()
    }
}
