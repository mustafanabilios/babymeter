import SwiftUI
import Charts

private struct GrowthPoint: Identifiable {
    let id = UUID()
    let ageMonths: Double
    let value: Double
    let series: String
}

struct GrowthChartsView: View {
    let baby: Baby
    let unitSystem: UnitSystem

    private var sortedLogs: [GrowthLog] { baby.growthLogs.sorted { $0.date < $1.date } }
    private var currentAgeMonths: Double { AgeFormatter.ageInMonths(for: baby.dateOfBirth) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            chartCard(title: "Weight", unitLabel: UnitConverter.weightUnitLabel(unitSystem)) {
                weightPoints
            }
            chartCard(title: "Length / Height", unitLabel: UnitConverter.lengthUnitLabel(unitSystem)) {
                lengthPoints
            }
        }
    }

    private var weightPoints: [GrowthPoint] {
        var points = sortedLogs.compactMap { log -> GrowthPoint? in
            guard let kg = log.weightKg else { return nil }
            let value = unitSystem == .metric ? kg : UnitConverter.kgToLb(kg)
            return GrowthPoint(ageMonths: AgeFormatter.ageInMonths(from: baby.dateOfBirth, to: log.date), value: value, series: "Logged")
        }
        points += referencePoints { ageMonths in
            let kg = GrowthNorms.expectedWeightKg(ageMonths: ageMonths)
            return unitSystem == .metric ? kg : UnitConverter.kgToLb(kg)
        }
        return points
    }

    private var lengthPoints: [GrowthPoint] {
        var points = sortedLogs.compactMap { log -> GrowthPoint? in
            guard let cm = log.heightCm else { return nil }
            let value = unitSystem == .metric ? cm : UnitConverter.cmToInches(cm)
            return GrowthPoint(ageMonths: AgeFormatter.ageInMonths(from: baby.dateOfBirth, to: log.date), value: value, series: "Logged")
        }
        points += referencePoints { ageMonths in
            let cm = GrowthNorms.expectedLengthCm(ageMonths: ageMonths)
            return unitSystem == .metric ? cm : UnitConverter.cmToInches(cm)
        }
        return points
    }

    private func referencePoints(_ valueAt: (Double) -> Double) -> [GrowthPoint] {
        let maxAge = max(currentAgeMonths, 1)
        let steps = 6
        return (0...steps).map { step in
            let age = maxAge * Double(step) / Double(steps)
            return GrowthPoint(ageMonths: age, value: valueAt(age), series: "Typical range")
        }
    }

    private func chartCard(title: String, unitLabel: String, points: () -> [GrowthPoint]) -> some View {
        let data = points()
        return VStack(alignment: .leading, spacing: 10) {
            Text("\(title) (\(unitLabel))").font(.bmBodyMedium(15)).foregroundStyle(BMColor.textPrimary)
            if data.contains(where: { $0.series == "Logged" }) {
                Chart(data) { point in
                    LineMark(
                        x: .value("Age (months)", point.ageMonths),
                        y: .value(title, point.value)
                    )
                    .foregroundStyle(by: .value("Series", point.series))
                    .interpolationMethod(.catmullRom)
                    .symbol(by: .value("Series", point.series))
                }
                .chartForegroundStyleScale([
                    "Logged": BMColor.coral,
                    "Typical range": BMColor.sage.opacity(0.6)
                ])
                .frame(height: 180)
            } else {
                Text("Log your first \(title.lowercased()) measurement to start a trend line.")
                    .font(.bmBody(12))
                    .foregroundStyle(BMColor.textSecondary)
            }
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }
}
