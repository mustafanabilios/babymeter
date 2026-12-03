import SwiftData
import Foundation

@Model
final class TeethingRecord {
    var id: UUID
    var toothName: String
    var eruptedDate: Date

    init(
        id: UUID = UUID(),
        toothName: String,
        eruptedDate: Date = .now
    ) {
        self.id = id
        self.toothName = toothName
        self.eruptedDate = eruptedDate
    }
}
