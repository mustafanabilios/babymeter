import SwiftUI

/// Wraps premium content: shows it directly when unlocked, otherwise shows a soft
/// locked preview that opens the paywall on tap.
struct PremiumLockedCard: View {
    let title: String
    let subtitle: String
    let icon: String
    @State private var showPaywall = false

    var body: some View {
        Button { showPaywall = true } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(BMColor.lavender.opacity(0.18)).frame(width: 44, height: 44)
                    Image(systemName: "lock.fill").foregroundStyle(BMColor.lavender)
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
        .buttonStyle(.plain)
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }
}
