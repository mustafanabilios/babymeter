import SwiftUI

/// A small daily note of encouragement for mom — the emotional heart of the dashboard.
struct EncouragementCard: View {
    var baby: Baby

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "heart.fill")
                .font(.system(size: 16))
                .foregroundStyle(BMColor.coral)
                .frame(width: 40, height: 40)
                .background(Circle().fill(BMColor.cardBackground.opacity(0.9)))
            VStack(alignment: .leading, spacing: 4) {
                Text("You're doing a great job, Mom 💕")
                    .font(.bmBodyMedium(15))
                    .foregroundStyle(BMColor.textPrimary)
                Text(BabyCopy.encouragement(for: baby))
                    .font(.bmBody(13))
                    .foregroundStyle(BMColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(background)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var background: some View {
        LinearGradient(
            colors: [
                baby.theme.accentColor.opacity(0.16),
                BMColor.sunshine.opacity(0.12)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .background(BMColor.cardBackground)
    }
}
