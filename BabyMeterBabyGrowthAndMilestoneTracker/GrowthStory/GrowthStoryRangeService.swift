import Foundation

enum GrowthStoryRange: String, CaseIterable, Identifiable {
    case all, lastThreeMonths, lastSixMonths, firstYear
    var id: String { rawValue }
    var title: String { switch self { case .all: "All time"; case .lastThreeMonths: "Last 3 months"; case .lastSixMonths: "Last 6 months"; case .firstYear: "First year" } }
}

enum GrowthStoryRangeService {
    static func items(_ items: [GrowthStoryItem], range: GrowthStoryRange, birthDate: Date, now: Date = .now, calendar: Calendar = .current) -> [GrowthStoryItem] {
        let interval: DateInterval?
        switch range {
        case .all: interval = nil
        case .lastThreeMonths: interval = calendar.date(byAdding: .month, value: -3, to: now).map { DateInterval(start: $0, end: now) }
        case .lastSixMonths: interval = calendar.date(byAdding: .month, value: -6, to: now).map { DateInterval(start: $0, end: now) }
        case .firstYear: interval = calendar.date(byAdding: .year, value: 1, to: birthDate).map { DateInterval(start: birthDate, end: $0) }
        }
        return interval.map { value in items.filter { value.contains($0.date) } } ?? items
    }

    static func exportText(babyName: String, items: [GrowthStoryItem], range: GrowthStoryRange) -> String {
        (["\(babyName)’s Growth Story", range.title, ""] + items.map { "\($0.date.formatted(date: .abbreviated, time: .omitted)) — \($0.title)" }).joined(separator: "\n")
    }
}
