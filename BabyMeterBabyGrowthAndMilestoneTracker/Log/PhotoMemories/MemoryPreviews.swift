import SwiftUI
import SwiftData

#Preview("Memories — text and photo fallback") {
    let baby = Baby(name: "Noor", sex: "female", dateOfBirth: Calendar.current.date(byAdding: .month, value: -5, to: .now)!)
    baby.photoMemories = [
        PhotoMemory(note: "A wonderfully giggly morning with Grandma.", ageAtMoment: "5 months", date: .now, babyID: baby.id, title: "Sunday giggles", tags: ["Family"], isFavorite: true),
        PhotoMemory(note: "Reached for the soft yellow duck.", ageAtMoment: "4 months", date: Calendar.current.date(byAdding: .day, value: -8, to: .now)!, babyID: baby.id)
    ]
    return NavigationStack { MemoriesView(baby: baby) }
        .modelContainer(for: [Baby.self, PhotoMemory.self, MilestoneEvent.self, GrowthLog.self, TeethingRecord.self, NurseChatMessage.self, GrowthStorySnapshot.self], inMemory: true)
}

#Preview("Growth Story — real events") {
    let baby = Baby(name: "Leo", sex: "male", dateOfBirth: Calendar.current.date(byAdding: .month, value: -3, to: .now)!)
    baby.photoMemories = [PhotoMemory(note: "Our first walk together.", ageAtMoment: "2 months", babyID: baby.id, title: "First walk")]
    baby.milestoneEvents = [MilestoneEvent(milestoneId: "so_2", achievedDate: .now)]
    return NavigationStack { GrowthStoryView(baby: baby) }
        .modelContainer(for: [Baby.self, PhotoMemory.self, MilestoneEvent.self, GrowthLog.self, TeethingRecord.self, NurseChatMessage.self, GrowthStorySnapshot.self], inMemory: true)
}
