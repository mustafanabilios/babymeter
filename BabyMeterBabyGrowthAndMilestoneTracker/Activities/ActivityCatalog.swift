import Foundation

enum ActivityFilter: String, CaseIterable, Identifiable {
    case movement, handsThinking, talkingListening, socialFeelings, sensesPlay
    var id: String { rawValue }
    var title: String { UserFacingLabel.resolve("activity.filter.\(rawValue)", context: "activity filter") }
}

enum DevelopmentalDomain: String, CaseIterable, Codable, Hashable {
    case movement, fineMotor, communication, socialEmotional, sensesPlay, problemSolving, pretendPlay, selfRegulation
    var title: String { UserFacingLabel.resolve("activity.domain.\(rawValue)", context: "developmental domain") }
    var filter: ActivityFilter { switch self {
    case .movement: .movement
    case .fineMotor, .problemSolving: .handsThinking
    case .communication: .talkingListening
    case .socialEmotional, .selfRegulation: .socialFeelings
    case .sensesPlay, .pretendPlay: .sensesPlay
    } }
    var icon: String { switch filter { case .movement: "figure.play"; case .handsThinking: "hand.raised.fill"; case .talkingListening: "bubble.left.and.bubble.right.fill"; case .socialFeelings: "heart.fill"; case .sensesPlay: "sparkles" } }
}

enum AgeBand: String, CaseIterable, Identifiable, Codable {
    case newborn, early, sitter, explorer, youngToddler, toddler, two, preschool
    var id: String { rawValue }
    var label: String { UserFacingLabel.resolve("activity.age.\(rawValue)", context: "age range") }
    var range: Range<Double> { switch self { case .newborn: 0..<3; case .early: 3..<6; case .sitter: 6..<9; case .explorer: 9..<12; case .youngToddler: 12..<18; case .toddler: 18..<24; case .two: 24..<36; case .preschool: 36..<72 } }
    static func band(for months: Double) -> Self { allCases.first(where: { $0.range.contains(months) }) ?? (months < 0 ? .newborn : .preschool) }
}

enum ActivityStatus: String, Codable { case notStarted, saved, tried, savedAndTried }

struct Activity: Identifiable, Hashable {
    let id: String
    let title: String
    let ageBand: AgeBand
    let domains: [DevelopmentalDomain]
    let duration: String
    let materials: [String]
    let summary: String
    let whyItHelps: String
    let steps: [String]
    let whatToNotice: String
    let easierVariation: String
    let harderVariation: String
    let safetyNote: String
    let relatedMilestoneIDs: [String]
    var icon: String { domains.first?.icon ?? "sparkles" }
}

typealias ActivityAgeBand = AgeBand
typealias ActivityDomain = DevelopmentalDomain
typealias PlayActivity = Activity

extension Activity {
    var band: AgeBand { ageBand }
    var domain: DevelopmentalDomain { domains[0] }
    var milestoneID: String? { relatedMilestoneIDs.first }
}

enum ActivityCatalog {
    private static func text(_ key: String, _ fallback: String) -> String { UserFacingLabel.resolve(key, fallback: fallback, context: "activity") }
    private static func make(_ id: String, _ title: String, _ band: AgeBand, _ domains: [DevelopmentalDomain], _ concept: String, _ milestone: String) -> Activity {
        Activity(id: id, title: text("activity.\(id).title", title), ageBand: band, domains: domains,
          duration: text("activity.duration.short", "5–10 min"),
          materials: [text("activity.material.space", "A comfortable, clear play space"), text("activity.material.caregiver", "A familiar caregiver")],
          summary: text("activity.\(id).summary", concept),
          whyItHelps: text("activity.why", "Warm, responsive play gives your child a chance to practice skills at their own pace."),
          steps: [text("activity.step.calm", "Choose a calm, awake moment."), text("activity.\(id).action", concept), text("activity.step.pause", "Pause and follow your child’s cues.")],
          whatToNotice: text("activity.notice", "Notice what captures their interest and how they communicate when they want more or need a break."),
          easierVariation: text("activity.easier", "Try for less time, move more slowly, or offer extra support."),
          harderVariation: text("activity.harder", "When this feels easy, add another turn or offer a little more choice."),
          safetyNote: text("activity.safety.standard", "Stay close and supervise. Use large, age-appropriate materials away from choking hazards and elevated surfaces. Stop if your child shows distress."),
          relatedMilestoneIDs: [milestone])
    }
    static let all: [Activity] = [
        make("n-face", "Face-to-Face Talk", .newborn, [.communication, .socialEmotional], "Talk softly face to face, pause, and respond to your baby’s sounds and expressions.", "so_2"),
        make("n-track", "Slow Tracking", .newborn, [.sensesPlay, .fineMotor], "Move a high-contrast object slowly from side to side for your baby to follow.", "vi_2"),
        make("n-sound", "Gentle Tummy Time", .newborn, [.movement], "Place your awake baby on their tummy for a short, closely supervised play time.", "gm_0_5"),
        make("n-tummy", "Cuddle and Sing", .newborn, [.communication, .socialEmotional], "Hold your baby close and sing a familiar, gentle song.", "la_0_5"),
        make("e-reach", "Reach and Grab", .early, [.fineMotor], "Offer one safe, easy-to-hold toy and let your baby reach and grasp.", "fm_4"),
        make("e-mirror", "Copy My Expression", .early, [.socialEmotional, .communication], "Make a simple facial expression, pause, and notice your baby’s response.", "la_4"),
        make("e-roll", "Roll Toward the Toy", .early, [.movement], "Place a favorite toy just to the side to encourage turning and rolling.", "gm_4"),
        make("e-rattle", "Texture Basket with One Safe Item", .early, [.sensesPlay, .fineMotor], "Let your baby explore one large, safe textured item with close supervision.", "fm_3"),
        make("s-peek", "Peekaboo with a Scarf", .sitter, [.socialEmotional, .problemSolving], "Briefly hide your face with a light scarf, then reappear and smile.", "so_6"),
        make("s-babble", "Tummy-Time Reach", .sitter, [.movement, .fineMotor], "During supervised tummy time, place a toy nearby for your baby to reach toward.", "gm_6"),
        make("s-transfer", "Bang and Listen", .sitter, [.fineMotor, .sensesPlay], "Show how to bang two safe objects and pause to listen to the sound.", "fm_5"),
        make("s-sit", "Name and Point", .sitter, [.communication], "Name and point to familiar people or objects around you.", "la_6"),
        make("x-container", "Container In and Out", .explorer, [.fineMotor, .problemSolving], "Put large safe objects into a wide container, then take them out together.", "fm_12"),
        make("x-wave", "Crawl-and-Follow", .explorer, [.movement, .socialEmotional], "Crawl a short distance, pause, and invite your baby to follow.", "gm_10"),
        make("x-cruise", "Wave Hello and Bye-Bye", .explorer, [.communication, .socialEmotional], "Wave during familiar greetings and goodbyes and invite your baby to join.", "so_9"),
        make("x-name", "Simple Action Songs", .explorer, [.communication, .movement], "Sing a simple song with repeated gestures your baby can watch and copy.", "so_9"),
        make("y-stack", "Stack and Knock Down", .youngToddler, [.fineMotor, .problemSolving], "Stack large blocks together, then let your child knock them down.", "fm_15"),
        make("y-words", "Follow One-Step Directions", .youngToddler, [.communication, .problemSolving], "Offer a simple familiar direction and give your child time to respond.", "la_15"),
        make("y-helper", "Push and Pull Walk", .youngToddler, [.movement], "Let your child push or pull a stable age-appropriate toy while walking.", "gm_15"),
        make("y-walk", "Pretend Care", .youngToddler, [.pretendPlay, .socialEmotional], "Pretend to feed, wash, or comfort a doll or stuffed toy.", "so_15"),
        make("t-doll", "Sort by One Feature", .toddler, [.problemSolving, .fineMotor], "Sort a few safe objects by one feature, such as color or shape.", "fm_18"),
        make("t-ball", "Body-Part Song", .toddler, [.communication, .sensesPlay], "Sing and point to familiar body parts together.", "so_18"),
        make("t-body", "Obstacle Cushions", .toddler, [.movement, .problemSolving], "Make a low path with firm cushions to step over or around with close supervision.", "gm_18"),
        make("t-tower", "Feelings in Faces", .toddler, [.socialEmotional, .communication], "Look at faces in a book or mirror and name simple feelings.", "so_18"),
        make("two-lines", "Pretend Grocery Shop", .two, [.pretendPlay, .communication], "Pretend to choose, name, and buy a few familiar play foods.", "la_24"),
        make("two-phrase", "Build a Bridge", .two, [.problemSolving, .fineMotor], "Use large blocks to build a bridge for a toy to go under or over.", "fm_24"),
        make("two-wash", "Red Light Green Light for Toddlers", .two, [.movement, .selfRegulation], "Practice starting on green and stopping on red at a toddler-friendly pace.", "gm_24"),
        make("two-throw", "Story Pause and Predict", .two, [.communication, .problemSolving], "Pause during a familiar story and ask what might happen next.", "la_24"),
        make("p-shapes", "Make-Believe Restaurant", .preschool, [.pretendPlay, .socialEmotional], "Take turns pretending to order, prepare, and serve a meal.", "so_48"),
        make("p-story", "Shape Hunt", .preschool, [.problemSolving, .communication], "Look around together for familiar shapes and name what you find.", "fm_36"),
        make("p-balance", "Copy My Pattern", .preschool, [.problemSolving, .fineMotor], "Make a short pattern with safe objects and invite your child to copy it.", "fm_36"),
        make("p-routine", "Storytelling with Three Pictures", .preschool, [.communication, .pretendPlay], "Arrange three pictures and tell a beginning, middle, and end together.", "la_36")
    ]
    static func activities(band: AgeBand, filter: ActivityFilter? = nil) -> [Activity] { all.filter { $0.ageBand == band && (filter == nil || $0.domains.contains { $0.filter == filter }) } }
    static func activities(band: AgeBand, domain: DevelopmentalDomain?) -> [Activity] { all.filter { $0.ageBand == band && (domain == nil || $0.domains.contains(domain!)) } }
    static func daily(for babyID: UUID, on date: Date = .now, from items: [Activity]) -> Activity? { guard !items.isEmpty else { return nil }; let day = Calendar(identifier: .gregorian).ordinality(of: .day, in: .era, for: date) ?? 0; return items[(babyID.uuidString.utf8.reduce(day) { (($0 &* 31) &+ Int($1)) & 0x7fffffff }) % items.count] }
}
