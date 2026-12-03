import Foundation

enum AgeFormatter {
    /// Returns a friendly "X months, Y days" (or "X years, Y months") label for a date of birth.
    static func label(for dateOfBirth: Date, on referenceDate: Date = .now) -> String {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day], from: dateOfBirth, to: referenceDate)
        let years = max(0, components.year ?? 0)
        let months = max(0, components.month ?? 0)
        let days = max(0, components.day ?? 0)

        if years >= 1 {
            let totalMonths = years * 12 + months
            return "\(totalMonths) month\(totalMonths == 1 ? "" : "s"), \(days) day\(days == 1 ? "" : "s")"
        }
        return "\(months) month\(months == 1 ? "" : "s"), \(days) day\(days == 1 ? "" : "s")"
    }

    /// Age expressed as a fractional number of months, used for milestone/growth lookups.
    static func ageInMonths(for dateOfBirth: Date, on referenceDate: Date = .now) -> Double {
        let seconds = referenceDate.timeIntervalSince(dateOfBirth)
        let days = seconds / 86400
        return max(0, days / 30.4375)
    }

    static func ageInMonths(from date: Date, to referenceDate: Date) -> Double {
        let seconds = referenceDate.timeIntervalSince(date)
        let days = seconds / 86400
        return max(0, days / 30.4375)
    }
}
