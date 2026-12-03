import Foundation

struct PrimaryTooth: Identifiable {
    let id = UUID()
    let name: String
    let earliestMonth: Int
    let latestMonth: Int

    var ageRangeLabel: String { "\(earliestMonth)–\(latestMonth) months" }
}

struct PermanentTooth: Identifiable {
    let id = UUID()
    let name: String
    let ageYears: Int

    var ageLabel: String { "\(ageYears) years" }
}

enum TeethingData {
    static let primaryTeeth: [PrimaryTooth] = [
        PrimaryTooth(name: "Central incisor", earliestMonth: 6, latestMonth: 8),
        PrimaryTooth(name: "Lateral incisor", earliestMonth: 8, latestMonth: 11),
        PrimaryTooth(name: "1st molar", earliestMonth: 10, latestMonth: 16),
        PrimaryTooth(name: "Canine", earliestMonth: 16, latestMonth: 20),
        PrimaryTooth(name: "2nd molar", earliestMonth: 20, latestMonth: 30)
    ]

    static let permanentTeeth: [PermanentTooth] = [
        PermanentTooth(name: "1st molar", ageYears: 6),
        PermanentTooth(name: "Central incisor", ageYears: 7),
        PermanentTooth(name: "Lateral incisor", ageYears: 8),
        PermanentTooth(name: "Canine", ageYears: 10),
        PermanentTooth(name: "1st premolar", ageYears: 11),
        PermanentTooth(name: "2nd premolar", ageYears: 12),
        PermanentTooth(name: "2nd molar", ageYears: 13),
        PermanentTooth(name: "Wisdom tooth", ageYears: 22)
    ]

    static let delayedTeethingThresholdMonths = 13
    static let totalPrimaryTeethCount = 20
}
