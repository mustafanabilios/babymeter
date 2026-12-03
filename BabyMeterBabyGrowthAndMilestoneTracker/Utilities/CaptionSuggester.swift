import Foundation

/// A lightweight, on-device caption suggestion — warm phrasing built from the
/// memory's own note and age, never inventing new facts about the moment.
enum CaptionSuggester {
    private static let openers = [
        "%@ and already so full of life —",
        "%@, and this moment says it all:",
        "At %@, little moments like this add up to everything:"
    ]

    static func suggest(ageLabel: String, note: String?) -> String {
        let opener = String(format: openers[abs(ageLabel.hashValue) % openers.count], ageLabel)
        if let note, !note.trimmingCharacters(in: .whitespaces).isEmpty {
            return "\(opener) \(note.trimmingCharacters(in: .whitespaces))."
        }
        return "\(opener) a memory worth keeping forever."
    }
}
