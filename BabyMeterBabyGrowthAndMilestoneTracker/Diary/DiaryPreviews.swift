import SwiftUI
import SwiftData

@MainActor private func diaryPreview(theme: String, populated: Bool) -> some View {
    let container = try! ModelContainer(for: Baby.self, DiaryEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let baby = Baby(name: theme == "lavenderDream" ? "Lily" : "Noah", sex: "female", dateOfBirth: .now)
    baby.themeID = theme
    container.mainContext.insert(baby)
    if populated {
        container.mainContext.insert(DiaryEntry(babyID: baby.id, title: "That wonderful first laugh", body: "You laughed from your belly and soon the whole room was laughing with you.", date: .now, isFavorite: true, tags: ["Firsts", "Funny moments"]))
        container.mainContext.insert(DiaryEntry(babyID: baby.id, title: "A quiet afternoon", body: "We read your favorite book together.", date: Calendar.current.date(byAdding: .month, value: -1, to: .now)!, tags: ["Everyday"]))
    }
    return NavigationStack { DiaryView(baby: baby) }.modelContainer(container)
}

#Preview("Populated · Coral") { diaryPreview(theme: "coralSunrise", populated: true) }
#Preview("Populated · Lavender") { diaryPreview(theme: "lavenderDream", populated: true) }

#Preview("Long detail") {
    let baby = Baby(name: "Mia", sex: "female", dateOfBirth: .now)
    let entry = DiaryEntry(babyID: baby.id, title: "A whole day to remember", body: String(repeating: "A gentle, happy detail from this lovely day. ", count: 80), isFavorite: true, tags: ["Family", "Everyday"])
    return NavigationStack { DiaryDetailView(entry: entry, baby: baby) }.modelContainer(for: [Baby.self, DiaryEntry.self], inMemory: true)
}
