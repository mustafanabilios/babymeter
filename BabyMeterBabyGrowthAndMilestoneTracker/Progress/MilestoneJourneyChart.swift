import SwiftUI
import Charts

/// The milestone map: every milestone in view plotted by the age it typically
/// appears and the area it belongs to, with a "now" marker for the baby's age.
struct MilestoneJourneyChart: View {
    var baby: Baby
    var ageMonths: Double
    var points: [MilestoneMapPoint]

    private var accent: Color { baby.theme.accentColor }

    private var maxAge: Double {
        let furthest = points.map(\.ageMonths).max() ?? 12
        return max(furthest, ageMonths) + 1
    }

    private var areaOrder: [String] {
        Milestone.Domain.allCases.map(\.shortName)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Milestone map", subtitle: subtitle)
            chart
            legend
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var subtitle: String {
        "Each dot is one milestone at the age it usually shows up. The dashed line is where \(baby.name) is today."
    }

    private var chart: some View {
        Chart {
            ForEach(points) { point in
                PointMark(
                    x: .value("Typical age (months)", point.ageMonths),
                    y: .value("Area", point.domain.shortName)
                )
                .foregroundStyle(point.kind.color(accent: accent))
                .symbolSize(point.kind == .achieved ? 90 : 55)
            }
            RuleMark(x: .value("Now", ageMonths))
                .foregroundStyle(accent.opacity(0.55))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                .annotation(position: .top, alignment: .center, spacing: 2) {
                    Text("now")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                }
        }
        .chartXScale(domain: 0...maxAge)
        .chartYScale(domain: areaOrder)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) { value in
                AxisGridLine().foregroundStyle(BMColor.textSecondary.opacity(0.12))
                AxisValueLabel {
                    if let months = value.as(Double.self) {
                        Text("\(Int(months.rounded()))m")
                            .font(.system(size: 10))
                            .foregroundStyle(BMColor.textSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine().foregroundStyle(BMColor.textSecondary.opacity(0.08))
                AxisValueLabel {
                    if let area = value.as(String.self) {
                        Text(area)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(BMColor.textPrimary)
                    }
                }
            }
        }
        .frame(height: 196)
        .padding(.top, 8)
    }

    private var legend: some View {
        HStack(spacing: 12) {
            ForEach(MilestoneStatusKind.allCases) { kind in
                HStack(spacing: 5) {
                    Circle()
                        .fill(kind.color(accent: accent))
                        .frame(width: 7, height: 7)
                    Text(kind.title)
                        .font(.system(size: 10.5))
                        .foregroundStyle(BMColor.textSecondary)
                }
            }
        }
    }
}
