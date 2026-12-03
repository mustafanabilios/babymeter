import Foundation

struct Milestone: Identifiable, Codable, Hashable {
    enum Domain: String, Codable, CaseIterable {
        case grossMotor
        case fineMotor
        case social
        case language
        case hearing
        case vision

        var displayName: String {
            switch self {
            case .grossMotor: return "Gross Motor"
            case .fineMotor: return "Fine Motor"
            case .social: return "Personal & Social"
            case .language: return "Language"
            case .hearing: return "Hearing"
            case .vision: return "Vision"
            }
        }

        var symbolName: String {
            switch self {
            case .grossMotor: return "figure.walk"
            case .fineMotor: return "hand.raised.fill"
            case .social: return "face.smiling.fill"
            case .language: return "bubble.left.and.text.bubble.right.fill"
            case .hearing: return "ear.fill"
            case .vision: return "eye.fill"
            }
        }
    }

    let id: String
    let domain: Domain
    let ageLabel: String
    let ageMonths: Double
    let description: String
    let explanation: String
}
