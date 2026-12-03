import SwiftUI

/// "Coming Next" — the milestones on the near horizon, as a soft horizontal strip.
struct ComingNextStrip: View {
    var baby: Baby
    var milestones: [Milestone]
    var onSelect: (Milestone) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Coming Next")
                    .font(.bmHeading(18))
                    .foregroundStyle(BMColor.textPrimary)
                Text("In the next few weeks")
                    .font(.bmBody(12))
                    .foregroundStyle(BMColor.textSecondary)
            }
            if milestones.isEmpty {
                emptyState
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(milestones) { milestone in
                            Button { onSelect(milestone) } label: {
                                card(for: milestone)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollClipDisabled()
            }
        }
    }

    private var emptyState: some View {
        Text("You're all caught up on what's typical for \(baby.name)'s age — new milestones will appear here as \(baby.subjectPronoun) grows.")
            .font(.bmBody(13))
            .foregroundStyle(BMColor.textSecondary)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BMColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private func card(for milestone: Milestone) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: milestone.domain.symbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(baby.theme.accentColor)
                .frame(width: 42, height: 42)
                .background(Circle().fill(baby.theme.accentColor.opacity(0.14)))
            Text(milestone.description)
                .font(.bmBodyMedium(13))
                .foregroundStyle(BMColor.textPrimary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(milestone.ageLabel)
                .font(.bmBody(11))
                .foregroundStyle(BMColor.textSecondary)
        }
        .padding(14)
        .frame(width: 132, height: 168, alignment: .topLeading)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 3)
    }
}
