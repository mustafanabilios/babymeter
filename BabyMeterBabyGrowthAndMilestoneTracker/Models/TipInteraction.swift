import Foundation
import SwiftData

/// Per-baby history for a catalog tip. Inline defaults preserve migration compatibility.
@Model
final class TipInteraction {
    var id: UUID = UUID()
    var babyID: UUID = UUID()
    var tipID: String = ""
    var lastShownAt: Date? = nil
    var dismissedAt: Date? = nil
    var savedAt: Date? = nil
    var triedAt: Date? = nil
    var updatedAt: Date = Date.now
    var baby: Baby? = nil

    init(baby: Baby, tipID: String) {
        self.baby = baby; self.babyID = baby.id; self.tipID = tipID
    }
}
