import Foundation
import SwiftData

enum CheckInMoment: String, CaseIterable, Identifiable {
    case smile, newSound, movement, play, cuddle, firsts, everyday

    var id: String { rawValue }
    var title: String { UserFacingLabel.resolve("checkin.moment.\(rawValue)", context: "check-in moment") }
    var icon: String {
        switch self {
        case .smile: "face.smiling"
        case .newSound: "waveform"
        case .movement: "figure.play"
        case .play: "balloon"
        case .cuddle: "heart"
        case .firsts: "sparkles"
        case .everyday: "sun.max"
        }
    }
}

struct DailyCheckInPrompt: Equatable {
    let id: String
    let text: String
}

enum DailyCheckInStore {
    static func day(containing date: Date, calendar: Calendar = .current) -> Date { calendar.startOfDay(for: date) }
    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func scoped(_ items: [DailyCheckIn], babyID: UUID) -> [DailyCheckIn] {
        items.filter { $0.babyID == babyID }.sorted {
            if $0.localDay != $1.localDay { return $0.localDay > $1.localDay }
            return $0.createdAt > $1.createdAt
        }
    }

    static func today(in items: [DailyCheckIn], babyID: UUID, now: Date = .now, calendar: Calendar = .current) -> DailyCheckIn? {
        let key = dayKey(for: now, calendar: calendar)
        return scoped(items, babyID: babyID).first { !$0.calendarDayKey.isEmpty ? $0.calendarDayKey == key : calendar.isDate($0.localDay, inSameDayAs: now) }
    }

    /// Upserts instead of relying on a schema uniqueness constraint, preserving migration safety.
    @MainActor static func upsert(in context: ModelContext, baby: Baby, date: Date = .now,
                                  prompt: DailyCheckInPrompt, note: String, moments: [String],
                                  calendar: Calendar = .current) throws -> DailyCheckIn {
        let target = day(containing: date, calendar: calendar)
        let key = dayKey(for: date, calendar: calendar)
        let babyID = baby.id
        let descriptor = FetchDescriptor<DailyCheckIn>(predicate: #Predicate { $0.babyID == babyID })
        let matches = try context.fetch(descriptor).filter {
            (!$0.calendarDayKey.isEmpty && $0.calendarDayKey == key) ||
            ($0.calendarDayKey.isEmpty && calendar.isDate($0.localDay, inSameDayAs: target))
        }.sorted { $0.createdAt < $1.createdAt }
        let item = matches.first ?? DailyCheckIn(baby: baby, localDay: target, promptID: prompt.id, prompt: prompt.text, calendarDayKey: key)
        if matches.isEmpty { baby.dailyCheckIns.append(item) }
        // A saved prompt is immutable; only populate fields migrated from an older schema.
        if item.promptID.isEmpty { item.promptID = prompt.id }
        if item.prompt.isEmpty { item.prompt = prompt.text }
        item.calendarDayKey = key
        item.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        item.momentTypes = CheckInMoment.allCases.map(\.rawValue).filter(Set(moments).contains)
        item.updatedAt = .now
        for duplicate in matches.dropFirst() { context.delete(duplicate) }
        try context.save()
        return item
    }
}

enum DailyCheckInPromptProvider {
    private static let libraries: [[(String, String)]] = [
        [("newborn-close", "How did you and your baby feel close today?"), ("newborn-notice", "What tiny detail did you notice today?"), ("newborn-comfort", "What brought your baby comfort today?")],
        [("baby-smile", "What brought out a smile today?"), ("baby-sound", "What sound would you like to remember?"), ("baby-play", "What did your baby enjoy exploring today?")],
        [("moving-play", "What movement caught your eye today?"), ("moving-connect", "How did you connect during play today?"), ("moving-new", "What felt new today?")],
        [("growing-personality", "What showed your baby’s personality today?"), ("growing-joy", "What small moment brought joy today?"), ("growing-everyday", "What everyday detail would you like to keep?")]
    ]

    static func prompt(babyID: UUID, date: Date, birthDate: Date, calendar: Calendar = .current) -> DailyCheckInPrompt {
        let months = max(0, calendar.dateComponents([.month], from: birthDate, to: date).month ?? 0)
        let band = min(libraries.count - 1, months < 3 ? 0 : months < 6 ? 1 : months < 12 ? 2 : 3)
        let ordinal = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        let seed = babyID.uuidString.utf8.reduce(0) { ($0 &* 31 &+ Int($1)) & 0x7fffffff }
        let entry = libraries[band][(seed + ordinal) % libraries[band].count]
        return DailyCheckInPrompt(id: "\(band).\(entry.0)", text: UserFacingLabel.resolve("checkin.prompt.\(entry.0)", fallback: entry.1, context: "check-in prompt"))
    }
}
