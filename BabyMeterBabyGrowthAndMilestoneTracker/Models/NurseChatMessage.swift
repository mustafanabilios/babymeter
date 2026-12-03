import SwiftData
import Foundation

@Model
final class NurseChatMessage {
    var id: UUID
    var question: String
    var answer: String
    var matchedDomain: String? // e.g. "grossMotor", "nutrition"
    var date: Date

    init(
        id: UUID = UUID(),
        question: String,
        answer: String,
        matchedDomain: String? = nil,
        date: Date = .now
    ) {
        self.id = id
        self.question = question
        self.answer = answer
        self.matchedDomain = matchedDomain
        self.date = date
    }
}
