import SwiftData
import Foundation

@Model
final class GrowthLog {
    var id: UUID
    var date: Date
    var heightCm: Double?
    var weightKg: Double?
    var headCircCm: Double?

    init(
        id: UUID = UUID(),
        date: Date = .now,
        heightCm: Double? = nil,
        weightKg: Double? = nil,
        headCircCm: Double? = nil
    ) {
        self.id = id
        self.date = date
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.headCircCm = headCircCm
    }
}
