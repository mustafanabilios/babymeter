import Foundation

struct MonthlyRecap: Identifiable {
    let id: Int // monthIndex
    let ageLabel: String
    let milestones: [Milestone]
    let growthNote: String?
    let photoData: Data?

    var monthIndex: Int { id }
}

enum MonthlyRecapBuilder {
    static func recaps(for baby: Baby) -> [MonthlyRecap] {
        let totalMonths = Int(AgeFormatter.ageInMonths(for: baby.dateOfBirth))
        guard totalMonths >= 0 else { return [] }
        return (0...totalMonths).reversed().map { monthIndex in
            build(monthIndex: monthIndex, baby: baby)
        }
    }

    private static func build(monthIndex: Int, baby: Baby) -> MonthlyRecap {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .month, value: monthIndex, to: baby.dateOfBirth) ?? baby.dateOfBirth
        let end = calendar.date(byAdding: .month, value: monthIndex + 1, to: baby.dateOfBirth) ?? start

        let milestonesThisMonth = baby.milestoneEvents
            .filter { $0.achievedDate >= start && $0.achievedDate < end }
            .compactMap { MilestoneSeedData.milestone(for: $0.milestoneId) }

        let logsSorted = baby.growthLogs.sorted { $0.date < $1.date }
        let before = logsSorted.last { $0.date < start }
        let within = logsSorted.last { $0.date >= start && $0.date < end }
        var growthNote: String?
        if let within, let before {
            let weightDelta = (within.weightKg ?? 0) - (before.weightKg ?? 0)
            let lengthDelta = (within.heightCm ?? 0) - (before.heightCm ?? 0)
            if weightDelta != 0 || lengthDelta != 0 {
                growthNote = String(format: "Grew %.1f cm and gained %.2f kg this month.", max(lengthDelta, 0), max(weightDelta, 0))
            }
        }

        let memoryPhoto = baby.photoMemories
            .filter { $0.date >= start && $0.date < end }
            .sorted { $0.date > $1.date }
            .first?.photoData
        let snapshotPhoto = baby.growthStorySnapshots.first { $0.monthIndex == monthIndex }?.photoData

        let ageLabel = monthIndex == 0 ? "Newborn" : "\(monthIndex) month\(monthIndex == 1 ? "" : "s") old"

        return MonthlyRecap(
            id: monthIndex,
            ageLabel: ageLabel,
            milestones: milestonesThisMonth,
            growthNote: growthNote,
            photoData: memoryPhoto ?? snapshotPhoto
        )
    }
}
