import SwiftUI

struct FeatureNavCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(tint.opacity(0.18)).frame(width: 44, height: 44)
                Image(systemName: icon).foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.bmBodyMedium(15)).foregroundStyle(BMColor.textPrimary)
                Text(subtitle).font(.bmBody(12)).foregroundStyle(BMColor.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(BMColor.textSecondary)
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }
}
