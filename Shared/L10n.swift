import Foundation

/// BabyMeter is written side by side in English and Arabic: every string lives next to
/// its translation so the two never drift apart. `tr("Hello", "مرحبًا")`.
enum L10n {
    /// "en" or "ar". Resolved at launch and whenever the language changes in Settings.
    static var code: String = L10n.systemCode

    static var isArabic: Bool { code == "ar" }

    /// The language the system picked for this app (Settings ▸ BabyMeter ▸ Language).
    static var systemCode: String {
        let preferred = Bundle.main.preferredLocalizations.first ?? Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("ar") ? "ar" : "en"
    }

    /// Latin digits in both languages keeps numbers, charts and dates consistent.
    static var locale: Locale { isArabic ? arabic : english }
    private static let arabic = Locale(identifier: "ar@numbers=latn")
    private static let english = Locale(identifier: "en_US")
}

func tr(_ en: String, _ ar: String) -> String { L10n.isArabic ? ar : en }

/// A bilingual piece of content.
struct LText: Hashable, Sendable {
    let en: String
    let ar: String
    init(_ en: String, _ ar: String) { self.en = en; self.ar = ar }
    var text: String { L10n.isArabic ? ar : en }
}

/// Counted nouns. Arabic has singular, dual, few (3–10) and many (11+) forms.
enum Count {
    static func days(_ n: Int) -> String { make(n, "day", "days", "يوم", "يومان", "أيام", "يومًا") }
    static func weeks(_ n: Int) -> String { make(n, "week", "weeks", "أسبوع", "أسبوعان", "أسابيع", "أسبوعًا") }
    static func months(_ n: Int) -> String { make(n, "month", "months", "شهر", "شهران", "أشهر", "شهرًا") }
    static func years(_ n: Int) -> String { make(n, "year", "years", "سنة", "سنتان", "سنوات", "سنة") }

    static func make(_ n: Int, _ singular: String, _ plural: String,
                     _ one: String, _ two: String, _ few: String, _ many: String) -> String {
        guard L10n.isArabic else { return "\(n) \(n == 1 ? singular : plural)" }
        let r = n % 100
        switch n {
        case 1: return one
        case 2: return two
        default:
            if (3...10).contains(r) { return "\(n) \(few)" }
            if n > 100 && r < 3 { return "\(n) \(one)" }
            return "\(n) \(many)"
        }
    }

    /// Joins two counted parts: "6 weeks, 3 days" / "6 أسابيع و3 أيام".
    static func join(_ a: String, _ b: String) -> String {
        L10n.isArabic ? "\(a) و\(b)" : "\(a), \(b)"
    }
}

extension Date {
    /// "12 March 2026" / "12 مارس 2026"
    var longText: String { DateText.formatter("dMMMMyyyy").string(from: self) }

    /// "12 Mar" / "12 مارس"
    var shortText: String { DateText.formatter("dMMM").string(from: self) }
}

/// Date formatters are slow to make and quick to use, so there is one per pattern and language.
enum DateText {
    private static let cache = NSCache<NSString, DateFormatter>()

    static func formatter(_ template: String) -> DateFormatter {
        let key = "\(template)-\(L10n.code)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let f = DateFormatter()
        f.locale = L10n.locale
        f.setLocalizedDateFormatFromTemplate(template)
        cache.setObject(f, forKey: key)
        return f
    }
}
