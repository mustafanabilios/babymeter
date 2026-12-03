import Foundation

/// Reference growth norms sourced from Nelson Essentials of Pediatrics.
/// Used only as gentle reference lines / talking points — never a diagnosis.
enum GrowthNorms {

    /// Expected weight in kilograms for a given age in months (birth = 3.3 kg average).
    static func expectedWeightKg(ageMonths: Double) -> Double {
        let birth = 3.3
        if ageMonths <= 0 { return birth }
        if ageMonths <= 4 { return birth + 0.75 * ageMonths }
        let atFour = birth + 0.75 * 4
        if ageMonths <= 8 { return atFour + 0.5 * (ageMonths - 4) }
        let atEight = atFour + 0.5 * 4
        if ageMonths <= 12 { return atEight + 0.25 * (ageMonths - 8) }
        let years = ageMonths / 12
        return years * 2 + 8
    }

    /// Expected supine length / standing height in centimeters for a given age in months.
    static func expectedLengthCm(ageMonths: Double) -> Double {
        let points: [(months: Double, cm: Double)] = [
            (0, 50), (6, 68), (12, 75), (24, 87)
        ]
        if ageMonths >= 24 {
            let years = ageMonths / 12
            return years * 5 + 80
        }
        return interpolate(ageMonths, points: points)
    }

    /// Expected head circumference in centimeters for a given age in months.
    static func expectedHeadCircCm(ageMonths: Double) -> Double {
        let points: [(months: Double, cm: Double)] = [
            (0, 35), (6, 42), (12, 45), (24, 47.5), (144, 52)
        ]
        return interpolate(ageMonths, points: points)
    }

    private static func interpolate(_ x: Double, points: [(months: Double, cm: Double)]) -> Double {
        guard let first = points.first else { return 0 }
        if x <= first.months { return first.cm }
        for i in 0..<(points.count - 1) {
            let a = points[i]
            let b = points[i + 1]
            if x >= a.months && x <= b.months {
                let fraction = (x - a.months) / (b.months - a.months)
                return a.cm + fraction * (b.cm - a.cm)
            }
        }
        return points.last?.cm ?? 0
    }

    /// Mid-arm circumference thresholds (ages 1–4 years), in cm.
    static let macNormalThresholdCm = 14.0
    static let macSubclinicalThresholdCm = 12.0
}
