import Foundation
import SwiftData

@Model
final class ActivityRecord {
    var id: UUID = UUID()
    var babyID: UUID = UUID()
    var activityID: String = ""
    var isSaved: Bool = false
    var isTried: Bool = false
    var updatedAt: Date = Date.now

    init(babyID: UUID, activityID: String, isSaved: Bool = false, isTried: Bool = false) {
        self.babyID = babyID; self.activityID = activityID
        self.isSaved = isSaved; self.isTried = isTried
    }
}
