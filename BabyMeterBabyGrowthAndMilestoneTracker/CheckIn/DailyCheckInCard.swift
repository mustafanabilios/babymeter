import SwiftUI
import SwiftData

struct DailyCheckInCard: View {
    let baby: Baby
    @Query(sort: \DailyCheckIn.localDay, order: .reverse) private var all: [DailyCheckIn]
    private var today: DailyCheckIn? { DailyCheckInStore.today(in: all, babyID: baby.id) }
    private var prompt: String { today?.prompt ?? DailyCheckInPromptProvider.prompt(babyID: baby.id, date: .now, birthDate: baby.dateOfBirth).text }

    var body: some View {
        NavigationLink { DailyCheckInEditor(baby: baby, checkIn: today) } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: today == nil ? "sun.max.fill" : "checkmark.circle.fill")
                    .font(.title2).foregroundStyle(baby.theme.accentColor)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Today’s Check-in").font(.bmBodyMedium())
                    Text(prompt).font(.bmBody(15)).lineLimit(2)
                    Text(today == nil ? "A small pause to notice today together" : "Checked in today")
                        .font(.bmBody(13)).foregroundStyle(BMColor.textSecondary)
                    Text(today == nil ? "Check in" : "View today’s moment")
                        .font(.bmBodyMedium(13)).foregroundStyle(baby.theme.accentColor)
                        .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(16).background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card))
            .overlay(RoundedRectangle(cornerRadius: BMRadius.card).stroke(baby.theme.accentColor.opacity(0.22)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(today == nil ? "Today’s Check-in, not completed" : "Today’s Check-in, completed")
    }
}

#Preview("Check-in card") {
    NavigationStack { DailyCheckInCard(baby: Baby(name: "Mia", sex: "female", dateOfBirth: Calendar.current.date(byAdding: .month, value: -5, to: .now)!)).padding() }
}
