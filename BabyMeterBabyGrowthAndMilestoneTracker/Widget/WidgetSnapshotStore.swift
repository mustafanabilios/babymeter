import Foundation
import WidgetKit

/// A deliberately small payload shared with the widget. It excludes notes,
/// health history, questions, answers, and Timeline photo content.
struct BabyWidgetSnapshot: Codable, Equatable {
    let babyName: String
    let dateOfBirth: Date
    let themeHex: [String]
    let activityTitle: String
    let activityID: String
    let upcomingMilestone: String?
    let storyCount: Int
    let showPhoto: Bool
    let showActivity: Bool
    let showMilestone: Bool
    let showCheckIn: Bool
    let hidePersonalDetails: Bool
    let generatedAt: Date
}

enum WidgetSnapshotStore {
    static let suite = "group.com.superapp.babymeterbabygrowthandmilestonbf0d3"
    static let key = "active-baby-widget-v2.json"
    private static let fileName = "active-baby-widget-v2.json"

    static func write(baby: Baby, storyCount: Int, date: Date = .now) {
        let ageMonths = AgeFormatter.ageInMonths(for: baby.dateOfBirth, on: date)
        let activity = LocalActivityProvider().activity(for: baby.id, ageMonths: ageMonths, on: date)
        let milestone = MilestoneSeedData.all
            .filter { $0.ageMonths >= Double(ageMonths) }
            .sorted { $0.ageMonths < $1.ageMonths }
            .first?.description
        let palettes: [String: [String]] = [
            "coralSunrise": ["FF7E67", "FFF0B3"], "lavenderDream": ["8E7CC3", "F3D9FA"],
            "sageMeadow": ["3F8F5C", "EEF6D2"], "skyBloom": ["3F9BD1", "EAF9E2"],
            "berryBliss": ["C2185B", "FCE1EC"], "buttercup": ["F0B429", "FFF6DA"],
            "oceanMint": ["1B998B", "D4F6EE"], "peachBlossom": ["FF6F91", "FFEFE9"]
        ]
        let settings = UserDefaults.standard
        let value = BabyWidgetSnapshot(
            babyName: baby.name,
            dateOfBirth: baby.dateOfBirth,
            themeHex: palettes[baby.themeID] ?? palettes["coralSunrise"]!,
            activityTitle: activity?.title ?? "Share a quiet moment together",
            activityID: activity?.id ?? "",
            upcomingMilestone: milestone,
            storyCount: max(0, storyCount),
            showPhoto: settings.bool(forKey: AppStorageKey.widgetShowPhoto),
            showActivity: settings.object(forKey: AppStorageKey.widgetShowActivity) == nil || settings.bool(forKey: AppStorageKey.widgetShowActivity),
            showMilestone: settings.object(forKey: AppStorageKey.widgetShowMilestone) == nil || settings.bool(forKey: AppStorageKey.widgetShowMilestone),
            showCheckIn: settings.object(forKey: AppStorageKey.widgetCheckInShortcut) == nil || settings.bool(forKey: AppStorageKey.widgetCheckInShortcut),
            hidePersonalDetails: settings.bool(forKey: AppStorageKey.widgetHideLockDetails),
            generatedAt: date
        )
        guard let data = try? JSONEncoder().encode(value) else { return }

        // Keep both shared mechanisms in sync. The file is the primary transport;
        // shared defaults remains a compatibility fallback for installed widgets.
        if let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: suite
        ) {
            let destination = container.appendingPathComponent(fileName)
            try? data.write(to: destination, options: .atomic)
        }
        if let defaults = UserDefaults(suiteName: suite) {
            defaults.set(data, forKey: key)
            defaults.synchronize()
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
