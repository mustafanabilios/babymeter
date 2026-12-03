import Foundation

enum AppTheme: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        case .system: return "System"
        }
    }
}

enum UnitSystem: String, CaseIterable, Identifiable {
    case metric, imperial
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .metric: return "Metric (cm, kg)"
        case .imperial: return "Imperial (in, lb)"
        }
    }
}

enum AppStorageKey {
    static let theme = "bm.theme"
    static let unitSystem = "bm.unitSystem"
    static let trialStartDate = "bm.trialStartDate"
    static let hasCompletedOnboarding = "bm.hasCompletedOnboarding"
    static let hasUnlockedLifetime = "bm.hasUnlockedLifetime"
    static let milestoneRemindersEnabled = "bm.milestoneRemindersEnabled"
    static let selectedBabyID = "bm.selectedBabyID"
    static let dailyCheckInReminderEnabled = "bm.dailyCheckInReminderEnabled"
    static let dailyCheckInReminderTime = "bm.dailyCheckInReminderTime"
    static let parentTipReminderEnabled = "bm.parentTipReminderEnabled"
    static let parentTipReminderTime = "bm.parentTipReminderTime"
    static let notificationHistoryRetention = "bm.notificationHistoryRetention"
    static let contextualTipsEnabled = "bm.contextualTipsEnabled"
    static let growthStoryPeriod = "bm.growthStoryPeriod"
    static let growthStoryIncludePhotos = "bm.growthStoryIncludePhotos"
    static let notificationMasterEnabled = "bm.notificationMasterEnabled"
    static let weeklyRecapEnabled = "bm.weeklyRecapEnabled"
    static let memoryReminderEnabled = "bm.memoryReminderEnabled"
    static let notificationPreferredTime = "bm.notificationPreferredTime"
    static let quietHoursStart = "bm.quietHoursStart"
    static let quietHoursEnd = "bm.quietHoursEnd"
    static let lowFrequencySummary = "bm.lowFrequencySummary"
    static let widgetShowPhoto = "bm.widgetShowPhoto"
    static let widgetShowActivity = "bm.widgetShowActivity"
    static let widgetShowMilestone = "bm.widgetShowMilestone"
    static let widgetCheckInShortcut = "bm.widgetCheckInShortcut"
    static let widgetHideLockDetails = "bm.widgetHideLockDetails"
}
