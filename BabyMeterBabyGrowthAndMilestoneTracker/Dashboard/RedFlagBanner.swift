import SwiftUI

struct RedFlagBanner: View {
    let babyName: String
    let overdueMilestone: Milestone

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "hand.raised.fill")
                .foregroundStyle(BMColor.flagAmber)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text("A gentle note")
                    .font(.bmBodyMedium(14))
                    .foregroundStyle(BMColor.flagAmber)
                Text("\(babyName) hasn't yet reached \"\(overdueMilestone.description)\" — many babies vary, so this is just a nudge to mention it at your next pediatrician visit, not a diagnosis.")
                    .font(.bmBody(13))
                    .foregroundStyle(BMColor.textPrimary)
            }
        }
        .padding(16)
        .background(BMColor.flagAmber.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }
}
