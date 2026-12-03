import SwiftUI

struct NutritionView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                sectionCard(title: "Weaning guidelines", icon: "leaf.fill", tint: BMColor.sage) {
                    ForEach(NutritionData.weaningGuidelines) { guideline in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(guideline.title).font(.bmBodyMedium(14))
                            Text(guideline.detail).font(.bmBody(13)).foregroundStyle(BMColor.textSecondary)
                        }
                        .padding(.bottom, 4)
                    }
                }
                sectionCard(title: "Introducing foods", icon: "list.number", tint: BMColor.coral) {
                    ForEach(Array(NutritionData.introductionOrder.enumerated()), id: \.offset) { index, item in
                        Text("\(index + 1). \(item)").font(.bmBody(14))
                    }
                }
                bulletCard(title: "Limit", icon: "minus.circle.fill", tint: BMColor.sunshine, items: NutritionData.limitList)
                bulletCard(title: "Avoid", icon: "xmark.circle.fill", tint: BMColor.flagAmber, items: NutritionData.avoidList)
                sectionCard(title: "Daily calorie needs", icon: "flame.fill", tint: BMColor.coral) {
                    ForEach(NutritionData.caloricRequirements) { row in
                        rowView(row)
                    }
                }
                sectionCard(title: "Daily protein needs", icon: "bolt.fill", tint: BMColor.lavender) {
                    ForEach(NutritionData.proteinRequirements) { row in
                        rowView(row)
                    }
                }
                sectionCard(title: "Daily water needs", icon: "drop.fill", tint: BMColor.sage) {
                    ForEach(NutritionData.waterRequirements) { row in
                        rowView(row)
                    }
                }
                bulletCard(title: "Good to know", icon: "lightbulb.fill", tint: BMColor.sunshine, items: NutritionData.commonWeaningNotes)
            }
            .padding(20)
        }
        .background(BMColor.background)
        .navigationTitle("Nutrition & Weaning")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func rowView(_ row: AgeValueRow) -> some View {
        HStack {
            Text(row.ageLabel).font(.bmBody(14))
            Spacer()
            Text(row.value).font(.bmBodyMedium(14)).foregroundStyle(BMColor.textSecondary)
        }
    }

    private func sectionCard<Content: View>(title: String, icon: String, tint: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon).foregroundStyle(tint)
                Text(title).font(.bmBodyMedium(16))
            }
            content()
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private func bulletCard(title: String, icon: String, tint: Color, items: [String]) -> some View {
        sectionCard(title: title, icon: icon, tint: tint) {
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(tint).frame(width: 5, height: 5).padding(.top, 7)
                    Text(item).font(.bmBody(13))
                }
            }
        }
    }
}
