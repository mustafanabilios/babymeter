import SwiftUI

/// Reusable milestone completion ring, themed to the baby's own gradient.
struct MilestoneRingView: View {
    var percent: Int
    var colors: [Color]
    var size: CGFloat = 86
    var lineWidth: CGFloat = 9

    private var progress: Double { Double(min(100, max(0, percent))) / 100 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(colors.first?.opacity(0.15) ?? Color.gray.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(colors: colors + [colors.first ?? .clear], center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text("\(percent)%")
                .font(.system(size: size * 0.27, weight: .bold, design: .rounded))
                .foregroundStyle(BMColor.textPrimary)
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.9), value: progress)
    }
}

/// "At a Glance" — one warm, glanceable read on how the baby's milestones are going.
struct AtAGlanceCard: View {
    var baby: Baby
    var summary: MilestoneProgressSummary

    var body: some View {
        HStack(spacing: 16) {
            MilestoneRingView(percent: summary.percent, colors: baby.theme.colors)
            VStack(alignment: .leading, spacing: 5) {
                Text(BabyCopy.glanceHeadline(for: baby, summary: summary))
                    .font(.bmBodyMedium(16))
                    .foregroundStyle(BMColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(BabyCopy.glanceCaption(for: baby, summary: summary))
                    .font(.bmBody(12))
                    .foregroundStyle(BMColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(BMColor.textSecondary.opacity(0.7))
        }
        .padding(18)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var cardBackground: some View {
        ZStack {
            BMColor.cardBackground
            LinearGradient(
                colors: [baby.theme.accentColor.opacity(0.10), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}
