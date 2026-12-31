import Foundation

// MARK: - What a health note is

/// Health notes are stored as `CareLog` records (already synced and shared with the family):
/// `kind` says which, `amount` holds a temperature in °C, `detail` the text, `start` when,
/// and for a question `end` is the day it was asked at a visit.
enum HealthKind: String, CaseIterable {
    case temperature = "temp"
    case medicine = "med"
    case symptom
    case question
}

// MARK: - Well-baby check-ups

/// The routine check-ups pediatricians schedule in the first three years (AAP Bright Futures),
/// with what usually happens at each.
struct WellVisit: Identifiable {
    let id: String
    /// Age of the visit in days from birth.
    let day: Int
    let title: LText
    let focus: LText

    static let all: [WellVisit] = [
        .init(id: "newborn", day: 4, title: LText("First newborn visit", "زيارة المولود الأولى"),
              focus: LText("Weight since birth, feeding, jaundice and the cord.", "الوزن منذ الولادة، الرضاعة، الصفار والسرّة.")),
        .init(id: "1m", day: 30, title: LText("1-month check-up", "فحص الشهر الأول"),
              focus: LText("Weight gain, feeding, sleep, and how you are coping.", "زيادة الوزن، الرضاعة، النوم، وكيف حالك أنت.")),
        .init(id: "2m", day: 61, title: LText("2-month check-up", "فحص الشهرين"),
              focus: LText("First smiles, head control, growth. Usually a vaccine visit.", "أولى الابتسامات، تحكّم الرأس، النمو. عادةً زيارة تطعيم.")),
        .init(id: "4m", day: 122, title: LText("4-month check-up", "فحص الأربعة أشهر"),
              focus: LText("Rolling, reaching, laughing, growth. Usually a vaccine visit.", "التقلب، مدّ اليدين، الضحك، النمو. عادةً زيارة تطعيم.")),
        .init(id: "6m", day: 183, title: LText("6-month check-up", "فحص الستة أشهر"),
              focus: LText("Sitting with support, first foods, first teeth. Usually a vaccine visit.", "الجلوس بمساعدة، أول الأطعمة، أول الأسنان. عادةً زيارة تطعيم.")),
        .init(id: "9m", day: 274, title: LText("9-month check-up", "فحص التسعة أشهر"),
              focus: LText("Sitting alone, crawling, babbling. A developmental screening.", "الجلوس وحده، الحبو، المناغاة. تقييم للنمو.")),
        .init(id: "12m", day: 365, title: LText("1-year check-up", "فحص السنة"),
              focus: LText("Standing, first words, iron and lead checks in many places.", "الوقوف، أول الكلمات، وفحوص الحديد في أماكن كثيرة.")),
        .init(id: "15m", day: 456, title: LText("15-month check-up", "فحص 15 شهرًا"),
              focus: LText("Walking, words, pointing, growth.", "المشي، الكلمات، الإشارة، النمو.")),
        .init(id: "18m", day: 548, title: LText("18-month check-up", "فحص 18 شهرًا"),
              focus: LText("Words, pretend play, an autism screening.", "الكلمات، اللعب التخيلي، فحص التوحد.")),
        .init(id: "24m", day: 730, title: LText("2-year check-up", "فحص السنتين"),
              focus: LText("Two-word phrases, running, a second autism screening.", "جمل من كلمتين، الركض، فحص ثانٍ للتوحد.")),
        .init(id: "30m", day: 913, title: LText("30-month check-up", "فحص 30 شهرًا"),
              focus: LText("Talking, playing with others, a developmental screening.", "الكلام، اللعب مع الآخرين، تقييم للنمو.")),
        .init(id: "36m", day: 1095, title: LText("3-year check-up", "فحص الثلاث سنوات"),
              focus: LText("Speech, eyes, blood pressure, growth.", "الكلام، النظر، ضغط الدم، النمو.")),
    ]

    /// The next check-up from today (a visit up to 10 days ago still counts as "now").
    static func next(for baby: Baby, now: Date = .now) -> (visit: WellVisit, date: Date)? {
        let birth = Calendar.current.startOfDay(for: baby.birth)
        for v in all {
            guard let date = Calendar.current.date(byAdding: .day, value: v.day, to: birth) else { continue }
            if date >= Calendar.current.date(byAdding: .day, value: -10, to: now)! { return (v, date) }
        }
        return nil
    }
}

// MARK: - When a fever needs a call

/// When to call about a fever, by age (AAP, healthychildren.org). Never a dose: the app only records
/// what the parents gave, and points them to their pediatrician or pharmacist for doses.
enum FeverAdvice {
    enum Level: Int, Comparable {
        case none, watch, call, callNow
        static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }

    static let feverC = 38.0

    static func level(tempC: Double, ageDays: Int, feverHours: Double) -> Level {
        guard tempC >= feverC else { return .none }
        if ageDays < 91 { return .callNow }                       // under 3 months: 38.0 °C or more
        if tempC >= 40 { return .callNow }                        // 40 °C or more at any age
        if ageDays < 183 && tempC >= 38.3 { return .call }        // 3 to 6 months: 38.3 °C or more
        if tempC >= 39.4 { return .call }                         // over 6 months: 39.4 °C or more
        if ageDays < 730 && feverHours > 24 { return .call }      // under 2 years: fever over a day
        if feverHours > 72 { return .call }                       // any age: over 3 days
        return .watch
    }

    static func message(_ level: Level, name: String) -> LText {
        switch level {
        case .none:
            return LText("No fever in the last reading.", "لا حرارة في آخر قياس.")
        case .watch:
            return LText("A fever. Keep \(name) drinking and comfortable, and call if they look very unwell, are hard to wake or keep getting worse.",
                         "حرارة. اهتم بأن يشرب \(name) ويرتاح، واتصل بالطبيب إن بدا متعبًا جدًا أو صعب الإيقاظ أو يزداد سوءًا.")
        case .call:
            return LText("Call \(name)'s doctor today about this fever.", "اتصل بطبيب \(name) اليوم بخصوص هذه الحرارة.")
        case .callNow:
            return LText("Call the doctor now. At this age or this temperature, a fever needs to be checked right away.",
                         "اتصل بالطبيب الآن. في هذا العمر أو بهذه الحرارة يجب فحص الحرارة فورًا.")
        }
    }
}

// MARK: - Symptoms a parent can tap

enum SymptomChoice: String, CaseIterable, Identifiable {
    case cough, runnyNose, vomiting, diarrhea, rash, poorFeeding, fewerWetDiapers, earPulling, fussy, sleepy

    var id: String { rawValue }

    var title: LText {
        switch self {
        case .cough: LText("Cough", "سعال")
        case .runnyNose: LText("Runny nose", "رشح")
        case .vomiting: LText("Vomiting", "قيء")
        case .diarrhea: LText("Diarrhea", "إسهال")
        case .rash: LText("Rash", "طفح")
        case .poorFeeding: LText("Feeding less", "يرضع أقل")
        case .fewerWetDiapers: LText("Fewer wet diapers", "حفاضات مبللة أقل")
        case .earPulling: LText("Pulling at ear", "يشدّ أذنه")
        case .fussy: LText("Very fussy", "عصبي جدًا")
        case .sleepy: LText("Unusually sleepy", "نعسان أكثر من المعتاد")
        }
    }

    /// Fewer wet diapers and unusual sleepiness are worth a call on their own.
    var isWarning: Bool { self == .fewerWetDiapers || self == .sleepy }
}

// MARK: - Temperatures in the parent's units

enum TempUnit {
    static var usesFahrenheit: Bool { Locale.current.measurementSystem == .us }

    static func text(_ celsius: Double) -> String {
        let t = usesFahrenheit
            ? String(format: "%.1f°F", celsius * 9 / 5 + 32)
            : String(format: "%.1f°C", celsius)
        // Kept in one piece inside an Arabic sentence, or the sign and the number trade places.
        return L10n.isArabic ? "\u{2066}\(t)\u{2069}" : t
    }

    static func toCelsius(_ value: Double) -> Double { usesFahrenheit ? (value - 32) * 5 / 9 : value }
    static func fromCelsius(_ value: Double) -> Double { usesFahrenheit ? value * 9 / 5 + 32 : value }
    static var range: ClosedRange<Double> { usesFahrenheit ? 95...106 : 35...41 }
    static var step: Double { usesFahrenheit ? 0.2 : 0.1 }
    static var symbol: String { usesFahrenheit ? "°F" : "°C" }
}
