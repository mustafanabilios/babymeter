import Foundation
import SwiftData

/// A local, user-visible record of a reminder. Content is intentionally generic and never stores notes.
@Model
final class NotificationHistoryItem {
    var id: UUID = UUID()
    var babyID: UUID? = nil
    /// Stable scheduler identity used to upsert history independently of OS permission.
    var notificationID: String = ""
    var categoryRaw: String = "general"
    var title: String = ""
    var message: String = ""
    var createdAt: Date = Date.now
    var readAt: Date? = nil

    init(babyID: UUID? = nil, category: String, title: String, message: String, createdAt: Date = .now) {
        self.babyID = babyID; self.categoryRaw = category; self.title = title
        self.message = message; self.createdAt = createdAt
    }
}
