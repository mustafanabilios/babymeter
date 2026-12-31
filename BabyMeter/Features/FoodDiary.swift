import CoreData
import Foundation

// A taste is a `CareLog` with kind "food" (already synced and shared with the family, no new iCloud fields):
// `detail` is the food's id, then the reactions seen; `amount` is how the baby liked it; `start` is when.

enum Liking: Int, CaseIterable, Identifiable {
    case notYet = 1, okay = 2, loved = 3
    var id: Int { rawValue }
    var emoji: String {
        switch self {
        case .notYet: "😖"
        case .okay: "😐"
        case .loved: "😋"
        }
    }
    var title: LText {
        switch self {
        case .notYet: LText("Not yet", "ليس بعد")
        case .okay: LText("So-so", "عادي")
        case .loved: LText("Loved it", "أحبّه")
        }
    }
}

enum FoodReaction: String, CaseIterable, Identifiable {
    case breathing, swelling, hives, vomiting, diarrhea, rash
    var id: String { rawValue }
    var title: LText {
        switch self {
        case .breathing: LText("Trouble breathing, wheeze or hoarse voice", "صعوبة تنفس أو صفير أو بحّة")
        case .swelling: LText("Swollen lips, tongue or face", "تورم الشفاه أو اللسان أو الوجه")
        case .hives: LText("Hives", "شرى")
        case .vomiting: LText("Vomiting", "قيء")
        case .diarrhea: LText("Diarrhea", "إسهال")
        case .rash: LText("Rash around the mouth", "طفح حول الفم")
        }
    }
}

/// What to do about a reaction (AAP symptom checker, food allergy). It leans to the safe side on purpose.
enum ReactionAdvice {
    case none, doctor, emergency

    static func level(_ reactions: Set<FoodReaction>) -> ReactionAdvice {
        if reactions.isEmpty { return .none }
        if reactions.contains(.breathing) || reactions.contains(.swelling) { return .emergency }
        if reactions.contains(.hives) && reactions.contains(.vomiting) { return .emergency }
        return .doctor
    }

    var text: LText? {
        switch self {
        case .none: nil
        case .emergency: LText("Call your local emergency number now. This can be a severe allergic reaction.",
                               "اتصل برقم الطوارئ المحلي الآن. قد يكون هذا تفاعلًا تحسسيًا شديدًا.")
        case .doctor: LText("Stop this food and call your baby's doctor before offering it again. If hives spread over the body, vomiting repeats, the face swells, the baby goes limp or breathing changes, call emergency services right away.",
                            "أوقف هذا الطعام واتصل بطبيب طفلك قبل تقديمه مرة ثانية. وإذا انتشر الشرى على الجسم أو تكرر القيء أو تورم الوجه أو ارتخى الطفل أو تغيّر تنفسه فاتصل بالطوارئ فورًا.")
        }
    }
}

extension CareLog {
    static let foodKind = "food"
    var isFood: Bool { kind == Self.foodKind }
    var foodID: String { lines.first ?? "" }
    var foodReactions: [FoodReaction] {
        lines.count > 1 ? lines[1].split(separator: ",").compactMap { FoodReaction(rawValue: String($0)) } : []
    }
    var liking: Liking? { Liking(rawValue: Int(amount)) }
}

/// Everything the family has recorded about food, read once from the tastes.
struct FoodDiary {
    struct Record {
        let id: String
        var first: Date
        var last: Date
        var count: Int
        var liking: Liking?
        var reactions: [FoodReaction]
        let firstLog: NSManagedObjectID
        var lastLog: NSManagedObjectID
    }

    enum Status { case new, started, regular, reacted }

    let tried: [String: Record]
    let start: Date?

    init(_ logs: [CareLog]) {
        var map: [String: Record] = [:]
        for log in logs.sorted(by: { ($0.start ?? .distantPast) < ($1.start ?? .distantPast) }) {
            guard let at = log.start, !log.foodID.isEmpty else { continue }
            if var r = map[log.foodID] {
                r.last = at
                r.count += 1
                r.liking = log.liking ?? r.liking
                for x in log.foodReactions where !r.reactions.contains(x) { r.reactions.append(x) }
                r.lastLog = log.objectID
                map[log.foodID] = r
            } else {
                map[log.foodID] = Record(id: log.foodID, first: at, last: at, count: 1, liking: log.liking,
                                         reactions: log.foodReactions, firstLog: log.objectID, lastLog: log.objectID)
            }
        }
        tried = map
        start = map.values.map(\.first).min()
    }

    /// Newest first.
    var list: [Record] { tried.values.sorted { $0.first > $1.first } }
    var reacted: [Record] { list.filter { !$0.reactions.isEmpty } }

    /// Foods that count towards the free plan. Allergens never do: that record is about safety.
    var countedForPlan: Int { tried.keys.filter { FoodCatalog.food($0)?.allergen == nil }.count }

    func records(of allergen: Allergen) -> [Record] {
        tried.values.filter { FoodCatalog.food($0.id)?.allergen == allergen }
    }

    func status(_ allergen: Allergen) -> Status {
        let r = records(of: allergen)
        if r.isEmpty { return .new }
        if r.contains(where: { !$0.reactions.isEmpty }) { return .reacted }
        return r.reduce(0) { $0 + $1.count } >= 3 ? .regular : .started
    }

    /// The newest food, while it is still being watched: CDC advises one new food at a time, 3 to 5 days apart.
    static let watchDays = 3
    func watching(now: Date = .now) -> (record: Record, day: Int)? {
        guard let newest = list.first, newest.reactions.isEmpty else { return nil }
        let cal = Calendar.current
        let day = (cal.dateComponents([.day], from: cal.startOfDay(for: newest.first), to: cal.startOfDay(for: now)).day ?? 0) + 1
        return (1...Self.watchDays).contains(day) ? (newest, day) : nil
    }

    /// What to offer next: iron first, then a food group that is missing, and at most one new allergen.
    /// After a reaction, no new allergens: that is a conversation with the doctor.
    func ideas(askDoctorFirst: Bool, limit: Int = 3) -> [Food] {
        let groups = Dictionary(grouping: tried.keys.compactMap(FoodCatalog.food), by: \.group).mapValues(\.count)
        let ironTried = tried.keys.filter { FoodCatalog.food($0)?.iron == true }.count
        func score(_ f: Food) -> Int {
            var s = 0
            if f.iron { s += ironTried < 3 ? 4 : 1 }
            s += max(0, 3 - (groups[f.group] ?? 0))
            if f.allergen != nil { s += tried.count >= 3 ? 3 : -4 }
            return s
        }
        let open = FoodCatalog.all.enumerated().filter { _, f in
            guard tried[f.id] == nil else { return false }
            guard let a = f.allergen else { return true }
            if !reacted.isEmpty || status(a) != .new { return status(a) == .regular }
            return !(askDoctorFirst && [.peanut, .egg, .treeNut].contains(a))
        }
        .sorted { (score($0.element), -$0.offset) > (score($1.element), -$1.offset) }
        var out: [Food] = []
        for (_, f) in open where out.count < limit {
            if let a = f.allergen, status(a) == .new, out.contains(where: { $0.allergen.map { status($0) == .new } ?? false }) { continue }
            if out.filter({ $0.group == f.group }).count >= 2 { continue }
            out.append(f)
        }
        return out
    }
}

extension Baby {
    var foodDiary: FoodDiary { FoodDiary(foodList) }

    /// Shown from about four and a half months, when parents start asking, or as soon as something is recorded.
    var showsFoods: Bool { !foodList.isEmpty || (age.monthsDecimal >= 4.5 && age.months < 30) }
}

@MainActor
enum FoodLog {
    /// Different foods a free plan can record. The guide, the allergens and every safety note have no limit.
    static let freeFoods = 12

    static func needsPlus(_ food: Food, diary: FoodDiary, isPremium: Bool) -> Bool {
        !isPremium && food.allergen == nil && diary.tried[food.id] == nil && diary.countedForPlan >= freeFoods
    }

    @discardableResult
    static func add(_ food: Food, _ liking: Liking, at date: Date, to baby: Baby, by author: String) -> CareLog {
        let p = Persistence.shared
        let log = p.make(CareLog.self, for: baby)
        log.uuid = UUID()
        log.kind = CareLog.foodKind
        log.start = date
        log.amount = Double(liking.rawValue)
        log.detail = food.id
        log.createdBy = author
        log.baby = baby
        p.save()
        baby.objectWillChange.send()
        return log
    }

    static func set(_ reactions: Set<FoodReaction>, on log: CareLog, of baby: Baby) {
        let list = FoodReaction.allCases.filter(reactions.contains).map(\.rawValue).joined(separator: ",")
        log.detail = list.isEmpty ? log.foodID : log.foodID + "\n" + list
        Persistence.shared.save()
        baby.objectWillChange.send()
    }

    static func delete(_ log: CareLog, of baby: Baby) {
        Persistence.shared.delete(log)
        baby.objectWillChange.send()
    }
}
