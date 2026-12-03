import SwiftData
import Foundation

@Model
final class Baby {
    var id: UUID
    var name: String
    var sex: String // "male" | "female"
    var dateOfBirth: Date
    var gestationalAgeWeeks: Int?
    var wasHospitalized: Bool
    var hospitalizationNotes: String?
    var hasDiagnosedCondition: Bool
    var diagnosedConditionNotes: String?
    var birthWeightKg: Double?
    var birthLengthCm: Double?
    var birthHeadCircCm: Double?
    var feedingMethod: String? // "breastfed" | "formula" | "mixed"
    var familyHistoryNotes: String?
    var avatarImageData: Data?
    var createdAt: Date = Date.now
    var themeID: String = BabyTheme.default.id

    var theme: BabyTheme { BabyTheme.theme(for: themeID) }

    @Relationship(deleteRule: .cascade) var growthLogs: [GrowthLog] = []
    @Relationship(deleteRule: .cascade) var milestoneEvents: [MilestoneEvent] = []
    @Relationship(deleteRule: .cascade) var teethingRecords: [TeethingRecord] = []
    @Relationship(deleteRule: .cascade) var nurseChatMessages: [NurseChatMessage] = []
    @Relationship(deleteRule: .cascade) var growthStorySnapshots: [GrowthStorySnapshot] = []
    @Relationship(deleteRule: .cascade) var photoMemories: [PhotoMemory] = []
    @Relationship(deleteRule: .cascade) var dailyCheckIns: [DailyCheckIn] = []
    @Relationship(deleteRule: .cascade) var tipInteractions: [TipInteraction] = []

    init(
        id: UUID = UUID(),
        name: String,
        sex: String,
        dateOfBirth: Date
    ) {
        self.id = id
        self.name = name
        self.sex = sex
        self.dateOfBirth = dateOfBirth
        self.wasHospitalized = false
        self.hasDiagnosedCondition = false
    }
}
