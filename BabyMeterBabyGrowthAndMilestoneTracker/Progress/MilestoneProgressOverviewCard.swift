import SwiftUI

/// Hero visualization on the Progress screen: completion ring, a segmented
/// "whole journey" bar, and a legend of how every milestone is currently sitting.
struct MilestoneProgressOverviewCard: View {
    var baby: Baby
    var summary: MilestoneProgressSummary
    var tallies: [MilestoneStatusTally]

    private var accent: Color { baby.theme.accentColor }
    private var total: Int { tallies.reduce(0) { $0 + $1.count } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            topRow
            segmentedBar
            legend
        }
        .padding(18)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var topRow: some View {
        HStack(spacing: 16) {
            MilestoneRingView(percent: summary.percent, colors: baby.theme.colors, size: 92, lineWidth: 10)
            VStack(alignment: .leading, spacing: 5) {
                Text(headline)
                    .font(.bmBodyMedium(16))
                    .foregroundStyle(BMColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(caption)
                    .font(.bmBody(12))
                    .foregroundStyle(BMColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var headline: String {
        guard summary.hasMilestonesDue else { return "The journey is just beginning" }
        return "\(summary.achievedCount) of \(summary.dueCount) age-typical milestones logged"
    }

    private var caption: String {
        guard summary.hasMilestonesDue else {
            return "\(baby.name) is brand new — the first milestones will appear here within weeks."
        }
        return BabyCopy.glanceCaption(for: baby, summary: summary)
    }

    @ViewBuilder
    private var segmentedBar: some View {
        let visible = tallies.filter { $0.count > 0 }
        if total > 0 {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    ForEach(visible) { tally in
                        Capsule()
                            .fill(tally.kind.color(accent: accent))
                            .frame(width: width(for: tally, in: proxy.size.width, segments: visible.count))
                    }
                }
            }
            .frame(height: 12)
            .animation(.easeOut(duration: 0.6), value: total)
            .accessibilityLabel(accessibilitySummary(visible))
        }
    }

    private func width(for tally: MilestoneStatusTally, in totalWidth: CGFloat, segments: Int) -> CGFloat {
        let spacing = CGFloat(max(0, segments - 1)) * 2
        let usable = max(0, totalWidth - spacing)
        let share = CGFloat(tally.count) / CGFloat(max(1, total))
        return max(6, usable * share)
    }

    private func accessibilitySummary(_ visible: [MilestoneStatusTally]) -> String {
        visible.map { "\($0.count) \($0.kind.title)" }.joined(separator: ", ")
    }

    private var legend: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(tallies) { tally in
                HStack(spacing: 7) {
                    Circle()
                        .fill(tally.kind.color(accent: accent))
                        .frame(width: 8, height: 8)
                    Text(tally.kind.title)
                        .font(.bmBody(12))
                        .foregroundStyle(BMColor.textSecondary)
                    Spacer(minLength: 0)
                    Text("\(tally.count)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(BMColor.textPrimary)
                }
            }
        }
    }

    private var cardBackground: some View {
        ZStack {
            BMColor.cardBackground
            LinearGradient(
                colors: [accent.opacity(0.12), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}
