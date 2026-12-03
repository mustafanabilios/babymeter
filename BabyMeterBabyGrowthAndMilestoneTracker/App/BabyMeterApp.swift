import SwiftUI
import SwiftData
import RevenueCat

@main
struct BabyMeterApp: App {
    let modelContainer: ModelContainer

    init() {
        do {
            modelContainer = try ModelContainer(for: Baby.self, ActivityRecord.self, DiaryEntry.self, DailyCheckIn.self, TipInteraction.self, TimelineMoment.self, NotificationHistoryItem.self)
        } catch {
            fatalError("Failed to create SwiftData container: \(error)")
        }
        Purchases.configure(withAPIKey: "appl_MNQIhuASrIkDPSfvuBUoZYlSmOV")
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .task { await StoreManager.shared.start() }
        }
        .modelContainer(modelContainer)
    }
}
