import SwiftUI
import Charts

private struct DomainSegment: Identifiable {
    let id: String
    let area: String
    let series: String
    let count: Int
}

/// Horizontal bar chart comparing logged vs. still-to-log milestones in each
/// developmental area, counting only what is already age-appropriate.
struct MilestoneDomainChart: View {
    var baby: Baby
    var breakdown: [MilestoneDomainProgress]

    private let loggedLabel = "Logged"
    private let openLabel = "Still to log"

    private var accent: Color { baby.theme.accentColor }
    private var dueRows: [MilestoneDomainProgress] { breakdown.filter(\.isDueYet) }

    private var segments: [DomainSegment] {
        dueRows.flatMap { row in
            [
                DomainSegment(id: "\(row.id)-logged", area: row.domain.shortName, series: loggedLabel, count: row.achievedCount),
                DomainSegment(id: "\(row.id)-open", area: row.domain.shortName, series: openLabel, count: row.remainingCount)
            ]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Areas of growth", subtitle: subtitle)
            if dueRows.isEmpty {
                emptyState
            } else {
                chart
                if let bright = MilestoneProgressStats.brightestDomain(dueRows) {
                    highlight(bright)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var subtitle: String {
        "How \(baby.name)'s logged milestones spread across the six areas pediatricians watch."
    }

    private var chart: some View {
        Chart(segments) { segment in
            BarMark(
                x: .value("Milestones", segment.count),
                y: .value("Area", segment.area),
                height: .fixed(16)
            )
            .foregroundStyle(by: .value("Status", segment.series))
            .cornerRadius(5)
        }
        .chartForegroundStyleScale([
            loggedLabel: BMColor.sage,
            openLabel: accent.opacity(0.22)
        ])
        .chartLegend(position: .bottom, spacing: 10)
        .chartXAxis {
            AxisMarks(position: .bottom, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine().foregroundStyle(BMColor.textSecondary.opacity(0.12))
                AxisValueLabel {
                    if let count = value.as(Int.self) {
                        Text("\(count)")
                            .font(.system(size: 10))
                            .foregroundStyle(BMColor.textSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisValueLabel {
                    if let area = value.as(String.self) {
                        Text(area)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(BMColor.textPrimary)
                    }
                }
            }
        }
        .frame(height: CGFloat(dueRows.count) * 30 + 44)
    }

    private func highlight(_ row: MilestoneDomainProgress) -> some View {
        HStack(spacing: 8) {
            Image(systemName: row.domain.symbolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 26, height: 26)
                .background(Circle().fill(accent.opacity(0.14)))
            Text("Strongest so far: \(row.domain.displayName) — \(row.achievedCount) of \(row.dueCount) logged.")
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var emptyState: some View {
        Text("Once \(baby.name) is a little older, each area will fill in here so you can see the whole picture at a glance.")
            .font(.bmBody(13))
            .foregroundStyle(BMColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Small shared heading for the Progress screen's visualization sections.
struct SectionHeading: View {
    var title: String
    var subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.bmHeading(17))
                .foregroundStyle(BMColor.textPrimary)
            Text(subtitle)
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
