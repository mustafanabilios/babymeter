import SwiftUI

struct ActivityCard: View {
    let activity: Activity; let saved: Bool; let accent: Color; let save: () -> Void; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack { Image(systemName: activity.icon).foregroundStyle(accent); Spacer(); Button(action: save) { Image(systemName: saved ? "bookmark.fill" : "bookmark") }.buttonStyle(.plain).accessibilityLabel(saved ? "activity.unsave" : "activity.save") }
                Text(activity.title).font(.bmBodyMedium()).multilineTextAlignment(.leading)
                Text(activity.summary).font(.bmBody(14)).foregroundStyle(BMColor.textSecondary).lineLimit(3).multilineTextAlignment(.leading)
                Text(activity.duration).font(.caption.weight(.semibold)).foregroundStyle(accent)
            }.padding().frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading).background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card))
        }.buttonStyle(.plain)
    }
}
