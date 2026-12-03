import SwiftUI

struct DiaryCard: View {
    let baby: Baby
    var body: some View {
        NavigationLink { DiaryView(baby: baby) } label: {
            HStack(spacing: 16) {
                Image(systemName: "book.closed.fill").font(.title2).foregroundStyle(.white).frame(width: 50, height: 50).background(BMColor.heroGradient, in: RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 4) { Text("Baby Diary").font(.bmHeading(18)).foregroundStyle(BMColor.textPrimary); Text("Stories, little moments, and favorite memories").font(.bmBody(13)).foregroundStyle(BMColor.textSecondary).multilineTextAlignment(.leading) }
                Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }.padding(16).background(BMColor.cardBackground).clipShape(RoundedRectangle(cornerRadius: BMRadius.card)).shadow(color: .black.opacity(0.05), radius: 8, y: 3)
        }.buttonStyle(.plain).accessibilityHint("Opens \(baby.name)’s diary")
    }
}
