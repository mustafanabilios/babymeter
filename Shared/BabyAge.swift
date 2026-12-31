import Foundation

/// Everything about "how old is my baby", in one place: chronological age, the
/// corrected age used for babies born before 37 weeks, and the friendly text forms.
struct BabyAge: Equatable {
    let birthDate: Date
    let gestationalWeeks: Int
    let now: Date

    init(birthDate: Date, gestationalWeeks: Int = 40, now: Date = .now) {
        self.birthDate = birthDate
        self.gestationalWeeks = gestationalWeeks
        self.now = now
    }

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }()

    /// Completed days since birth (0 on the birthday itself).
    var days: Int {
        let cal = Self.calendar
        let start = cal.startOfDay(for: birthDate)
        let end = cal.startOfDay(for: now)
        return max(0, cal.dateComponents([.day], from: start, to: end).day ?? 0)
    }

    var weeks: Int { days / 7 }

    /// Completed calendar months plus remaining days.
    var monthsAndDays: (months: Int, days: Int) {
        let cal = Self.calendar
        let parts = cal.dateComponents([.month, .day], from: cal.startOfDay(for: birthDate), to: cal.startOfDay(for: now))
        return (max(0, parts.month ?? 0), max(0, parts.day ?? 0))
    }

    var months: Int { monthsAndDays.months }

    /// Fractional months, used for growth percentiles and content lookups.
    var monthsDecimal: Double { Double(days) / 30.4375 }

    // MARK: Prematurity

    /// Born before 37 completed weeks.
    var isPremature: Bool { gestationalWeeks >= 22 && gestationalWeeks < 37 }

    /// Weeks born early, measured against a 40-week due date.
    var weeksEarly: Int { isPremature ? 40 - gestationalWeeks : 0 }

    /// Corrected age is used for development until 24 months, as pediatricians do.
    var usesCorrectedAge: Bool { isPremature && monthsDecimal < 24 }

    var correctedDays: Int { max(0, days - weeksEarly * 7) }

    /// The age that should be compared with milestone checklists.
    var developmentalMonths: Double {
        usesCorrectedAge ? Double(correctedDays) / 30.4375 : monthsDecimal
    }

    /// The age to read a growth curve at: corrected until 24 months for a baby born early, like the milestones.
    /// Nil before the due date, when these curves don't apply yet.
    var growthMonths: Double? {
        usesCorrectedAge && days < weeksEarly * 7 ? nil : developmentalMonths
    }

    var developmentalWeeks: Int { usesCorrectedAge ? correctedDays / 7 : weeks }

    // MARK: Text

    /// "6 weeks, 3 days" · "4 months, 12 days" · "2 years, 3 months"
    var text: String { Self.describe(days: days, from: birthDate, to: now) }

    var correctedText: String {
        let corrected = Self.calendar.date(byAdding: .day, value: weeksEarly * 7, to: birthDate) ?? birthDate
        return Self.describe(days: correctedDays, from: corrected, to: now)
    }

    /// Big number + unit for widgets and the hero: ("4", "months") with "12 days" below.
    var headline: (value: String, unit: String, detail: String?) {
        let d = days
        if d == 0 { return ("1", tr("first day", "اليوم الأول"), nil) }
        if d < 14 { return ("\(d)", d == 1 ? tr("day old", "يوم") : unitWord(d, "days old", "أيام", "يومًا"), nil) }
        if d < 91 {
            let rest = d % 7
            return ("\(d / 7)", unitWord(d / 7, "weeks", "أسابيع", "أسبوعًا", singularEN: "week", singularAR: "أسبوع"),
                    rest > 0 ? Count.days(rest) : nil)
        }
        let md = monthsAndDays
        if md.months < 24 {
            return ("\(md.months)", unitWord(md.months, "months", "أشهر", "شهرًا", singularEN: "month", singularAR: "شهر"),
                    md.days > 0 ? Count.days(md.days) : nil)
        }
        let years = md.months / 12, rem = md.months % 12
        return ("\(years)", unitWord(years, "years", "سنوات", "سنة", singularEN: "year", singularAR: "سنة"),
                rem > 0 ? Count.months(rem) : nil)
    }

    private func unitWord(_ n: Int, _ en: String, _ arFew: String, _ arMany: String,
                          singularEN: String? = nil, singularAR: String? = nil) -> String {
        if L10n.isArabic {
            if n == 1, let s = singularAR { return s }
            return (n == 2 || (3...10).contains(n % 100)) ? arFew : arMany
        }
        if n == 1, let s = singularEN { return s }
        return en
    }

    static func describe(days: Int, from start: Date, to end: Date) -> String {
        if days == 0 { return tr("Born today", "اليوم الأول") }
        if days < 14 { return Count.days(days) }
        if days < 91 {
            let w = days / 7, d = days % 7
            return d == 0 ? Count.weeks(w) : Count.join(Count.weeks(w), Count.days(d))
        }
        let parts = calendar.dateComponents([.month, .day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end))
        let m = max(0, parts.month ?? 0), d = max(0, parts.day ?? 0)
        if m < 24 { return d == 0 ? Count.months(m) : Count.join(Count.months(m), Count.days(d)) }
        let y = m / 12, rm = m % 12
        return rm == 0 ? Count.years(y) : Count.join(Count.years(y), Count.months(rm))
    }

    // MARK: Month birthdays

    /// The next "month birthday" (1 month, 2 months…) and how many days away it is.
    var nextMonthBirthday: (months: Int, date: Date, daysLeft: Int) {
        let cal = Self.calendar
        let next = months + 1
        let date = cal.date(byAdding: .month, value: next, to: cal.startOfDay(for: birthDate)) ?? now
        let left = max(0, cal.dateComponents([.day], from: cal.startOfDay(for: now), to: date).day ?? 0)
        return (next, date, left)
    }

    /// True on 1-month, 2-month… anniversaries.
    var isMonthBirthday: Bool {
        let md = monthsAndDays
        return md.months > 0 && md.days == 0
    }

    /// Age at a past date, for labelling memories ("at 3 months, 12 days").
    static func text(birthDate: Date, at date: Date) -> String {
        BabyAge(birthDate: birthDate, now: date).text
    }
}
