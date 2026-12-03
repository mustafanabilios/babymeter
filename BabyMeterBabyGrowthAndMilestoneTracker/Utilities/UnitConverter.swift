import Foundation

/// All values are stored internally in metric (cm, kg). This converts only for display/input.
enum UnitConverter {
    static func cmToInches(_ cm: Double) -> Double { cm / 2.54 }
    static func inchesToCm(_ inches: Double) -> Double { inches * 2.54 }

    static func kgToLb(_ kg: Double) -> Double { kg * 2.20462 }
    static func lbToKg(_ lb: Double) -> Double { lb / 2.20462 }

    static func lengthString(cm: Double, system: UnitSystem) -> String {
        switch system {
        case .metric:
            return String(format: "%.1f cm", cm)
        case .imperial:
            return String(format: "%.1f in", cmToInches(cm))
        }
    }

    static func weightString(kg: Double, system: UnitSystem) -> String {
        switch system {
        case .metric:
            return String(format: "%.2f kg", kg)
        case .imperial:
            return String(format: "%.1f lb", kgToLb(kg))
        }
    }

    static func lengthUnitLabel(_ system: UnitSystem) -> String {
        system == .metric ? "cm" : "in"
    }

    static func weightUnitLabel(_ system: UnitSystem) -> String {
        system == .metric ? "kg" : "lb"
    }
}
