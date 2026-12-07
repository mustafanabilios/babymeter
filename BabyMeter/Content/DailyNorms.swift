import Foundation

// "Is today normal?" for the daily basics, by age. Ranges follow AAP / CDC newborn
// feeding and diaper guidance and the AASM / National Sleep Foundation sleep ranges.
// They are typical ranges to reassure, not targets to chase.

enum CareKind: String, CaseIterable, Identifiable {
    case feed, wet, dirty, sleep
    var id: String { rawValue }

    var title: String {
        switch self {
        case .feed: tr("Feed", "رضعة")
        case .wet: tr("Wet", "مبلل")
        case .dirty: tr("Dirty", "براز")
        case .sleep: tr("Sleep", "نوم")
        }
    }

    var icon: BMIcon {
        switch self {
        case .feed: .feeding
        case .wet: .crying
        case .dirty: .diapers
        case .sleep: .sleep
        }
    }

    var logged: String {
        switch self {
        case .feed: tr("Feed logged", "سُجّلت الرضعة")
        case .wet: tr("Wet diaper logged", "سُجّل حفاض مبلل")
        case .dirty: tr("Dirty diaper logged", "سُجّل حفاض براز")
        case .sleep: tr("Sleep started", "بدأ النوم")
        }
    }
}

struct DailyRange {
    let min: Int?
    let max: Int?
    let note: LText

    var text: String {
        switch (min, max) {
        case let (lo?, hi?): return "\(lo)–\(hi)"
        case let (lo?, nil): return "\(lo)+"
        default: return "—"
        }
    }
}

enum DailyNorms {
    /// Wet diapers in 24 hours, by day of life (1 = the day of birth).
    static func wet(dayOfLife: Int) -> DailyRange {
        let minimum = min(max(dayOfLife, 1), 6)
        let floor = dayOfLife >= 5 ? 6 : minimum
        return DailyRange(min: floor, max: nil,
                          note: LText("By day 5, most babies have at least 6 wet diapers a day.",
                                      "بحلول اليوم الخامس، لدى معظم الأطفال 6 حفاضات مبللة يوميًا على الأقل."))
    }

    /// Dirty diapers in 24 hours.
    static func dirty(dayOfLife: Int) -> DailyRange {
        switch dayOfLife {
        case ...2: return DailyRange(min: 1, max: nil, note: LText("The first poops are dark and sticky.", "البراز الأول داكن ولزج."))
        case 3: return DailyRange(min: 2, max: nil, note: LText("Poop is turning greenish then yellow.", "يتحول البراز إلى الأخضر ثم الأصفر."))
        case 4...42: return DailyRange(min: 3, max: nil, note: LText("Breastfed babies usually poop 3+ times a day in the first 6 weeks; formula-fed babies may go less often.",
                                                                     "يتبرز الرضيع طبيعيًا 3 مرات أو أكثر يوميًا في أول 6 أسابيع، وقد يقل ذلك مع الحليب الصناعي."))
        default: return DailyRange(min: nil, max: nil, note: LText("After 6 weeks, anything from several a day to once every few days can be normal if it's soft.",
                                                                    "بعد 6 أسابيع، قد يكون من عدة مرات يوميًا إلى مرة كل بضعة أيام طبيعيًا إن كان البراز طريًا."))
        }
    }

    /// Milk feeds in 24 hours.
    static func feeds(months: Double) -> DailyRange {
        switch months {
        case ..<1: return DailyRange(min: 8, max: 12, note: LText("Newborns feed 8–12 times in 24 hours, often in clusters.", "يرضع المولود 8–12 مرة في اليوم، وغالبًا على دفعات متقاربة."))
        case ..<3: return DailyRange(min: 7, max: 10, note: LText("Feeds space out a little as tummies grow.", "تتباعد الرضعات قليلًا مع كبر المعدة."))
        case ..<6: return DailyRange(min: 6, max: 8, note: LText("Most babies take 6–8 feeds a day now.", "يرضع معظم الأطفال 6–8 مرات يوميًا الآن."))
        case ..<12: return DailyRange(min: 4, max: 6, note: LText("Milk feeds go down as solid meals go up.", "تقل رضعات الحليب مع زيادة الوجبات الصلبة."))
        default: return DailyRange(min: nil, max: nil, note: LText("Meals and snacks replace most milk feeds.", "تحل الوجبات محل معظم رضعات الحليب."))
        }
    }

    /// Total sleep in 24 hours, in hours (naps included).
    static func sleepHours(months: Double) -> (low: Double, high: Double) {
        switch months {
        case ..<4: return (14, 17)
        case ..<12: return (12, 16)
        case ..<24: return (11, 14)
        default: return (10, 13)
        }
    }
}

/// Counts for the last 24 hours and what they mean.
struct DailySummary {
    enum Status { case empty, onPace, onTrack, low }

    let wet: Int
    let dirty: Int
    let feeds: Int
    let sleepHours: Double
    let coverageHours: Double
    let wetRange: DailyRange
    let dirtyRange: DailyRange
    let feedRange: DailyRange
    let sleepRange: (low: Double, high: Double)

    init(logs: [CareLog], age: BabyAge, now: Date = .now) {
        let windowStart = now.addingTimeInterval(-24 * 3600)
        let recent = logs.filter { ($0.start ?? .distantPast) >= windowStart || ($0.end ?? .distantPast) >= windowStart }
        wet = recent.filter { $0.kind == CareKind.wet.rawValue && ($0.start ?? .distantPast) >= windowStart }.count
        dirty = recent.filter { $0.kind == CareKind.dirty.rawValue && ($0.start ?? .distantPast) >= windowStart }.count
        feeds = recent.filter { $0.kind == CareKind.feed.rawValue && ($0.start ?? .distantPast) >= windowStart }.count
        var seconds: Double = 0
        for log in recent where log.kind == CareKind.sleep.rawValue {
            let s = max(log.start ?? now, windowStart)
            let e = min(log.end ?? now, now)
            if e > s { seconds += e.timeIntervalSince(s) }
        }
        sleepHours = seconds / 3600
        let earliest = recent.compactMap(\.start).min() ?? now
        coverageHours = max(0, min(24, now.timeIntervalSince(max(earliest, windowStart)) / 3600))
        let day = age.days + 1
        wetRange = DailyNorms.wet(dayOfLife: day)
        dirtyRange = DailyNorms.dirty(dayOfLife: day)
        feedRange = DailyNorms.feeds(months: age.monthsDecimal)
        sleepRange = DailyNorms.sleepHours(months: age.developmentalMonths)
    }

    /// A wet-diaper or feed count is only "low" once a whole day has been logged.
    func status(_ count: Int, _ range: DailyRange) -> Status {
        guard let minimum = range.min else { return count > 0 ? .onTrack : .empty }
        if count >= minimum { return .onTrack }
        if count == 0 && coverageHours < 1 { return .empty }
        if coverageHours < 20 { return .onPace }
        return .low
    }

    var hasAnyLogs: Bool { wet + dirty + feeds > 0 || sleepHours > 0 }

    /// One calm sentence for the whole day.
    var verdict: (text: String, isConcern: Bool) {
        if !hasAnyLogs {
            return (tr("Tap a button each time — BabyMeter tells you if the day looks normal.",
                       "اضغط الزر في كل مرة — وسيخبرك بيبي ميتر إن كان اليوم طبيعيًا."), false)
        }
        if status(wet, wetRange) == .low {
            return (tr("Fewer wet diapers than usual in 24 hours. Offer extra feeds; if it continues or your baby seems unwell, call your doctor.",
                       "حفاضات مبللة أقل من المعتاد خلال 24 ساعة. قدّم رضعات إضافية، وإن استمر ذلك أو بدا طفلك متعبًا فاتصل بالطبيب."), true)
        }
        if status(feeds, feedRange) == .low {
            return (tr("Fewer feeds than typical for this age in 24 hours. Watch wet diapers; if they drop too, call your doctor.",
                       "رضعات أقل من المعتاد لهذا العمر خلال 24 ساعة. راقب الحفاضات المبللة، وإن قلّت أيضًا فاتصل بالطبيب."), true)
        }
        if coverageHours < 20 {
            return (tr("Looking good so far. Keep logging — the full picture comes after 24 hours.",
                       "كل شيء جيد حتى الآن. استمر بالتسجيل — تكتمل الصورة بعد 24 ساعة."), false)
        }
        return (tr("Right in the usual range for this age. You're doing beautifully.",
                   "ضمن المدى المعتاد لهذا العمر تمامًا. أنت تقوم بعمل رائع."), false)
    }
}
