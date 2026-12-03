import Foundation

enum ParentTipCategory: String, CaseIterable, Identifiable {
    case forYou, play, milestones, memories, connection, everydayCare
    var id: String { rawValue }
    var title: String { UserFacingLabel.resolve("tips.category.\(rawValue)", context: "tip category") }
    var icon: String { switch self { case .forYou: "wand.and.stars"; case .play: "sparkles"; case .milestones: "flag.fill"; case .memories: "photo.fill"; case .connection: "heart.fill"; case .everydayCare: "sun.max.fill" } }
}
enum ParentTipEffort: String {
    case oneMinute, fiveMinutes, whenever
    var title: String {
        switch self {
        case .oneMinute: String(localized: "1 minute")
        case .fiveMinutes: String(localized: "5 minutes")
        case .whenever: String(localized: "Whenever it feels right")
        }
    }
}

struct ParentTip: Identifiable, Hashable {
    let id: String; let title: String; let category: ParentTipCategory; let effort: ParentTipEffort
    let minimumMonths: Double; let maximumMonths: Double
    let purpose: String; let steps: [String]; let observation: String; let easier: String; let retry: String; let safety: String
    let activityID: String?; let milestoneID: String?
    func applies(at months: Double) -> Bool { months >= minimumMonths && months < maximumMonths }
}

enum ParentTipCatalog {
    private static let safety = String(localized: "Stay nearby, follow your child’s cues, and stop if either of you is uncomfortable.")
    private static func tip(_ id: String, _ title: String, _ category: ParentTipCategory, _ range: Range<Double>, _ action: String, effort: ParentTipEffort = .oneMinute, activity: String? = nil, milestone: String? = nil) -> ParentTip {
        ParentTip(id: id, title: UserFacingLabel.resolve("tips.\(id).title", fallback: title, context: "parent tip"), category: category, effort: effort, minimumMonths: range.lowerBound, maximumMonths: range.upperBound,
          purpose: String(localized: "A small, pressure-free way to connect and notice what interests your child."),
          steps: [String(localized: "Choose a calm, awake moment."), UserFacingLabel.resolve("tips.\(id).action", fallback: action, context: "parent tip action"), String(localized: "Pause and let your child lead the next moment.")],
          observation: String(localized: "Notice interest, sounds, movement, or a need for a break—there is no right response."),
          easier: String(localized: "Make it shorter, slower, or offer more support."),
          retry: String(localized: "Not today? Try another day or choose a different idea. Skills and interests vary."), safety: safety,
          activityID: activity, milestoneID: milestone)
    }
    static let all: [ParentTip] = [
      tip("newborn-face", "Share a quiet face-to-face pause", .connection, 0..<3, "Hold your baby comfortably, speak softly, and pause for their response.", activity: "n-face", milestone: "so_2"),
      tip("newborn-light", "Follow gentle light and shadow", .play, 0..<3, "Move near a softly lit window and calmly describe what you see.", activity: "n-track"),
      tip("early-song", "Add a song to a familiar routine", .everydayCare, 3..<6, "Sing the same short song during a familiar transition.", activity: "e-mirror"),
      tip("early-reach", "Offer one easy-to-hold toy", .milestones, 3..<6, "Place one large safe toy within comfortable reach.", activity: "e-reach", milestone: "fm_4"),
      tip("sitter-turn", "Take turns making a sound", .connection, 6..<9, "Copy one sound, then wait to see what comes next.", activity: "s-babble"),
      tip("sitter-photo", "Save an everyday expression", .memories, 6..<9, "If the moment feels right, photograph an ordinary smile or curious look."),
      tip("explorer-wave", "Wave during real goodbyes", .milestones, 9..<12, "Wave and use the same simple words as someone leaves.", activity: "x-wave", milestone: "so_9"),
      tip("explorer-container", "Explore in and out", .play, 9..<12, "Offer a wide container and large safe objects to move in and out.", activity: "x-container"),
      tip("young-helper", "Invite one tiny helping turn", .everydayCare, 12..<18, "Invite your child to carry a soft item or place it in a basket.", activity: "y-helper"),
      tip("young-words", "Name what caught their eye", .connection, 12..<18, "Follow their gaze, name the object simply, and pause.", activity: "y-words", milestone: "la_15"),
      tip("toddler-feelings", "Name a feeling without fixing it", .connection, 18..<24, "Gently name a feeling you notice and stay close.", activity: "t-tower"),
      tip("toddler-choice", "Offer two comfortable choices", .everydayCare, 18..<24, "Offer two acceptable options and give plenty of response time."),
      tip("two-story", "Pause in a familiar story", .connection, 24..<36, "Pause before a familiar part and welcome any response.", activity: "two-throw", milestone: "la_24"),
      tip("two-memory", "Capture a favorite phrase", .memories, 24..<36, "Save a brief memory of a phrase or gesture you enjoyed today."),
      tip("preschool-pattern", "Make a tiny everyday pattern", .play, 36..<72, "Arrange two kinds of safe objects in a simple repeating pattern.", activity: "p-balance", milestone: "fm_36"),
      tip("preschool-recap", "Ask for one favorite moment", .memories, 36..<72, "At a calm time, share your own favorite moment and invite theirs.", effort: .whenever),
      tip("newborn-breathe", "Take one slow breath together", .forYou, 0..<3, "Settle somewhere supported and let one unhurried breath soften the moment.", effort: .oneMinute),
      tip("newborn-narrate", "Narrate one caring moment", .connection, 0..<3, "Use a warm voice to describe one thing you are doing together.", effort: .oneMinute),
      tip("early-texture", "Notice one safe texture", .play, 3..<6, "Let your baby feel one baby-safe texture while you describe it simply.", effort: .oneMinute),
      tip("early-rest", "Let quiet count as connection", .forYou, 3..<6, "Sit together without needing to entertain; notice what feels comfortable.", effort: .whenever),
      tip("sitter-peek", "Try a gentle peekaboo pause", .play, 6..<12, "Hide your face briefly, return with a smile, and pause for your child's cue.", effort: .oneMinute),
      tip("young-reset", "Make room for a tiny reset", .forYou, 12..<18, "Choose one routine and slow it down for a few comfortable breaths.", effort: .whenever),
      tip("toddler-notice", "Notice effort, not outcome", .connection, 18..<24, "Name one thing your child kept trying without praising a result.", effort: .oneMinute),
      tip("two-join", "Join their play without directing", .play, 24..<36, "Sit nearby, copy one part of their play, and let them choose what happens next.", effort: .fiveMinutes),
      tip("preschool-wonder", "Wonder out loud together", .connection, 36..<72, "Choose an everyday object and share one open-ended thing you wonder about.", effort: .fiveMinutes),
      tip("preschool-kindness", "Remember one kind moment", .memories, 36..<72, "Recall a small kind moment together and save it only if that feels right.", effort: .whenever)
    ]
    static func validated(_ tip: ParentTip) -> ParentTip {
        // Invalid optional links are intentionally treated as absent by navigation.
        tip
    }
    static func activity(for tip: ParentTip) -> Activity? { guard let id = tip.activityID else { return nil }; return ActivityCatalog.all.first { $0.id == id } }
    static func milestone(for tip: ParentTip) -> Milestone? { guard let id = tip.milestoneID else { return nil }; return MilestoneSeedData.all.first { $0.id == id } }
}
