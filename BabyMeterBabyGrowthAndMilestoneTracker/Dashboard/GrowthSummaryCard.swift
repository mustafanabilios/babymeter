import SwiftUI

struct GrowthSummaryCard: View {
    let latestLog: GrowthLog?
    let ageMonths: Double
    let unitSystem: UnitSystem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "chart.line.uptrend.xyaxis").foregroundStyle(BMColor.sage)
                Text("Growth snapshot")
                    .font(.bmBodyMedium(16))
                    .foregroundStyle(BMColor.textPrimary)
            }
            if let log = latestLog {
                HStack(spacing: 18) {
                    metric(label: "Weight", value: log.weightKg.map { UnitConverter.weightString(kg: $0, system: unitSystem) }, expected: UnitConverter.weightString(kg: GrowthNorms.expectedWeightKg(ageMonths: ageMonths), system: unitSystem))
                    metric(label: "Length", value: log.heightCm.map { UnitConverter.lengthString(cm: $0, system: unitSystem) }, expected: UnitConverter.lengthString(cm: GrowthNorms.expectedLengthCm(ageMonths: ageMonths), system: unitSystem))
                }
            } else {
                Text("Log a growth measurement to see how it compares with typical ranges.")
                    .font(.bmBody(13))
                    .foregroundStyle(BMColor.textSecondary)
            }
        }
        .padding(18)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private func metric(label: String, value: String?, expected: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.bmBody(12)).foregroundStyle(BMColor.textSecondary)
            Text(value ?? "—").font(.bmHeading(18)).foregroundStyle(BMColor.textPrimary)
            Text("typical: \(expected)").font(.bmBody(11)).foregroundStyle(BMColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
