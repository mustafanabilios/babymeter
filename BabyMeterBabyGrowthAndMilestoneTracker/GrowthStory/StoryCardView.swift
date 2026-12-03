import SwiftUI
import PhotosUI

struct StoryCardView: View {
    let babyName: String
    let recap: MonthlyRecap

    var body: some View {
        VStack(spacing: 0) {
            photoArea
            VStack(alignment: .leading, spacing: 12) {
                Text("\(babyName) — \(recap.ageLabel)")
                    .font(.bmHeading(20))
                    .foregroundStyle(.white)
                if let note = recap.growthNote {
                    Text(note)
                        .font(.bmBody(14))
                        .foregroundStyle(.white.opacity(0.9))
                }
                if !recap.milestones.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(recap.milestones.prefix(3)) { milestone in
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill").font(.system(size: 12))
                                Text(milestone.description).font(.bmBody(13))
                            }
                            .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                } else {
                    Text("A quiet, sweet month together. 💛")
                        .font(.bmBody(13))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(BMColor.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 16, y: 8)
    }

    @ViewBuilder
    private var photoArea: some View {
        if let data = recap.photoData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(height: 260)
                .clipped()
        } else {
            ZStack {
                Color.white.opacity(0.12)
                Image(systemName: "photo.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .frame(height: 180)
        }
    }
}
