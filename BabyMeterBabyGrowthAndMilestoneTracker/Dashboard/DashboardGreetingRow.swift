import SwiftUI

/// Top row of the dashboard: add-a-baby, a warm greeting, and reminder status.
struct DashboardGreetingRow: View {
    var baby: Baby
    var onAddBaby: () -> Void

    @AppStorage(AppStorageKey.milestoneRemindersEnabled) private var remindersEnabled = true

    var body: some View {
        HStack {
            circleButton(symbol: "plus", label: "Add another baby", action: onAddBaby)
            Spacer(minLength: 8)
            Text("\(BabyCopy.greeting()) 🍼")
                .font(.bmBodyMedium(14))
                .foregroundStyle(BMColor.textSecondary)
            Spacer(minLength: 8)
            NavigationLink {
                MilestoneProgressPage(baby: baby, initialFilter: .upcoming)
            } label: {
                bellIcon
            }
            .buttonStyle(.plain)
            .accessibilityLabel(remindersEnabled ? "Upcoming milestone reminders" : "Reminders are off")
        }
    }

    private func circleButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(baby.theme.accentColor)
                .frame(width: 38, height: 38)
                .background(Circle().fill(BMColor.cardBackground))
                .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
        }
        .accessibilityLabel(label)
    }

    private var bellIcon: some View {
        Image(systemName: remindersEnabled ? "bell.fill" : "bell.slash")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(remindersEnabled ? baby.theme.accentColor : BMColor.textSecondary)
            .frame(width: 38, height: 38)
            .background(Circle().fill(BMColor.cardBackground))
            .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
    }
}
