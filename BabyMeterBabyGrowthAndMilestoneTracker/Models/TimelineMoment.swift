import Foundation
import SwiftData

enum TimelineMomentKind: String, Codable, CaseIterable, Sendable {
    case moment, milestone, activity, diary, checkIn, guidance
}

enum TimelineMomentSource: String, Codable, Sendable {
    case timeline, photoMemory, diaryEntry, dailyCheckIn, milestoneEvent, nurseGuidance
}

struct TimelineAgeSnapshot: Codable, Equatable, Sendable {
    var months: Int
    var days: Int

    static func make(birthDate: Date, momentDate: Date, calendar: Calendar = .current) -> Self {
        guard momentDate >= birthDate else { return .init(months: 0, days: 0) }
        let values = calendar.dateComponents([.month, .day], from: birthDate, to: momentDate)
        return .init(months: max(0, values.month ?? 0), days: max(0, values.day ?? 0))
    }
}

@Model
final class TimelineMoment {
    var id: UUID = UUID()
    var babyID: UUID = UUID()
    var kindRaw: String = TimelineMomentKind.moment.rawValue
    var sourceRaw: String = TimelineMomentSource.timeline.rawValue
    var sourceRecordID: String = ""
    var date: Date = Date.now
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var title: String = ""
    var text: String = ""
    var tagsStorage: String = ""
    var isFavorite: Bool = false
    var isHidden: Bool = false
    var photoFilename: String? = nil
    var mediaAttachmentsData: Data = Data()
    var legacyPhotoData: Data = Data()
    var ageMonths: Int = 0
    var ageDays: Int = 0
    var milestoneID: String? = nil
    var activityID: String? = nil
    var guidanceID: UUID? = nil
    var linkedRecordID: UUID? = nil

    var kind: TimelineMomentKind { get { TimelineMomentKind(rawValue: kindRaw) ?? .moment } set { kindRaw = newValue.rawValue } }
    var source: TimelineMomentSource { get { TimelineMomentSource(rawValue: sourceRaw) ?? .timeline } set { sourceRaw = newValue.rawValue } }
    var tags: [String] {
        get { tagsStorage.split(separator: "\n").map(String.init) }
        set { tagsStorage = Array(Set(newValue.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })).sorted().joined(separator: "\n") }
    }
    var ageSnapshot: TimelineAgeSnapshot { .init(months: ageMonths, days: ageDays) }

    func recomputeAge(birthDate: Date, calendar: Calendar = .current) {
        let value = TimelineAgeSnapshot.make(birthDate: birthDate, momentDate: date, calendar: calendar)
        ageMonths = value.months
        ageDays = value.days
    }

    init(babyID: UUID, kind: TimelineMomentKind, source: TimelineMomentSource = .timeline,
         sourceRecordID: String = "", date: Date = .now, title: String = "", text: String = "",
         tags: [String] = [], isFavorite: Bool = false, photoFilename: String? = nil,
         legacyPhotoData: Data = Data(), age: TimelineAgeSnapshot = .init(months: 0, days: 0)) {
        self.babyID = babyID; self.kindRaw = kind.rawValue; self.sourceRaw = source.rawValue
        self.sourceRecordID = sourceRecordID; self.date = date; self.title = title; self.text = text
        self.tags = tags; self.isFavorite = isFavorite; self.photoFilename = photoFilename
        self.legacyPhotoData = legacyPhotoData; self.ageMonths = age.months; self.ageDays = age.days
    }
}
