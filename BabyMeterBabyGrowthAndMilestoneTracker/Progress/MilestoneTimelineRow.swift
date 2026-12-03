import SwiftUI

/// One entry in the progress timeline: age on the left, a connected marker, then the milestone card.
struct MilestoneTimelineRow: View {
    var item: MilestoneProgressItem
    var accentColor: Color
    var isFirst: Bool
    var isLast: Bool
    var onTap: () -> Void

    private var lineColor: Color { BMColor.textSecondary.opacity(0.22) }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 10) {
                ageColumn
                connector
                card
            }
        }
        .buttonStyle(.plain)
    }

    private var ageColumn: some View {
        let parts = item.milestone.ageLabel.split(separator: " ", maxSplits: 1)
        return VStack(alignment: .trailing, spacing: -1) {
            Text(parts.first.map(String.init) ?? item.milestone.ageLabel)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(BMColor.textPrimary)
            if parts.count > 1 {
                Text(String(parts[1]))
                    .font(.system(size: 10))
                    .foregroundStyle(BMColor.textSecondary)
            }
        }
        .frame(width: 46, alignment: .trailing)
        .padding(.top, 12)
    }

    private var connector: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(isFirst ? Color.clear : lineColor)
                .frame(width: 2, height: 14)
            marker
            Rectangle()
                .fill(isLast ? Color.clear : lineColor)
                .frame(width: 2)
                .frame(maxHeight: .infinity)
        }
        .frame(width: 22)
    }

    @ViewBuilder
    private var marker: some View {
        switch item.status {
        case .achieved:
            Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(BMColor.sage))
        case .inProgress:
            Circle()
                .fill(accentColor)
                .frame(width: 11, height: 11)
                .frame(width: 22, height: 22)
                .background(Circle().fill(accentColor.opacity(0.18)))
        case .notLoggedYet:
            Circle()
                .strokeBorder(BMColor.textSecondary.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                .frame(width: 18, height: 18)
                .frame(width: 22, height: 22)
        case .upcoming:
            Circle()
                .strokeBorder(BMColor.textSecondary.opacity(0.3), lineWidth: 2)
                .frame(width: 16, height: 16)
                .frame(width: 22, height: 22)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.milestone.description)
                .font(.bmBodyMedium(14))
                .foregroundStyle(BMColor.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(statusLabel)
                .font(.bmBody(11))
                .foregroundStyle(statusColor)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
        .padding(.bottom, 10)
    }

    private var cardBackground: some View {
        Group {
            if case .inProgress = item.status {
                accentColor.opacity(0.12)
            } else {
                BMColor.cardBackground
            }
        }
    }

    private var statusLabel: String {
        switch item.status {
        case .achieved(let date):
            return "Achieved on \(date.formatted(.dateTime.month(.abbreviated).day()))"
        case .inProgress:
            return "In progress"
        case .notLoggedYet:
            return "Not logged yet"
        case .upcoming:
            return "Upcoming"
        }
    }

    private var statusColor: Color {
        switch item.status {
        case .achieved: return BMColor.sage
        case .inProgress: return accentColor
        case .notLoggedYet, .upcoming: return BMColor.textSecondary
        }
    }
}
