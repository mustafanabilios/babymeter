#if DEBUG
import SwiftUI
import SwiftData

@MainActor private enum DailyCheckInPreviewData {
    static func make(populated: Bool) -> (ModelContainer, Baby, DailyCheckIn?) {
        let container = try! ModelContainer(
            for: Baby.self, GrowthLog.self, MilestoneEvent.self, TeethingRecord.self,
            NurseChatMessage.self, GrowthStorySnapshot.self, PhotoMemory.self, DailyCheckIn.self,
            ActivityRecord.self, DiaryEntry.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let baby = Baby(name: "Mia", sex: "female", dateOfBirth: Calendar.current.date(byAdding: .month, value: -5, to: .now)!)
        container.mainContext.insert(baby)
        guard populated else { return (container, baby, nil) }
        let checkIn = DailyCheckIn(baby: baby, localDay: Calendar.current.startOfDay(for: .now), promptID: "preview", prompt: "What brought out a smile today?", note: "A huge grin during peekaboo.", momentTypes: ["smile", "play"])
        baby.dailyCheckIns.append(checkIn)
        try! container.mainContext.save()
        return (container, baby, checkIn)
    }
}

#Preview("Editor · Empty · Light") {
    let data = DailyCheckInPreviewData.make(populated: false)
    NavigationStack { DailyCheckInEditor(baby: data.1, checkIn: nil) }
        .modelContainer(data.0)
        .preferredColorScheme(.light)
}

#Preview("Editor · Populated · Dark") {
    let data = DailyCheckInPreviewData.make(populated: true)
    NavigationStack { DailyCheckInEditor(baby: data.1, checkIn: data.2) }
        .modelContainer(data.0)
        .preferredColorScheme(.dark)
}

#Preview("History · Empty · Accessibility") {
    let data = DailyCheckInPreviewData.make(populated: false)
    NavigationStack { CheckInHistoryView(baby: data.1) }
        .modelContainer(data.0)
        .environment(\.dynamicTypeSize, .accessibility2)
}

#Preview("History · Populated") {
    let data = DailyCheckInPreviewData.make(populated: true)
    NavigationStack { CheckInHistoryView(baby: data.1) }
        .modelContainer(data.0)
}
#endif
