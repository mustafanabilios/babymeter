import SwiftUI
import CoreData
import Observation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, en, ar
    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: tr("System", "لغة الجهاز")
        case .en: "English"
        case .ar: "العربية"
        }
    }

    var resolvedCode: String {
        switch self {
        case .system: L10n.systemCode
        case .en: "en"
        case .ar: "ar"
        }
    }
}

enum ParentRole: String, CaseIterable, Identifiable {
    case mom, dad, caregiver
    var id: String { rawValue }

    var title: String {
        switch self {
        case .mom: tr("Mom", "أم")
        case .dad: tr("Dad", "أب")
        case .caregiver: tr("Caregiver", "مقدّم رعاية")
        }
    }

    /// The role's name in both languages: a parent may have saved things under either.
    var titles: [String] {
        switch self {
        case .mom: ["Mom", "أم"]
        case .dad: ["Dad", "أب"]
        case .caregiver: ["Caregiver", "مقدّم رعاية"]
        }
    }

    var greetingName: String {
        switch self {
        case .mom: tr("Mama", "ماما")
        case .dad: tr("Dad", "بابا")
        case .caregiver: ""
        }
    }
}

/// What the parent worried about in onboarding — used to order the Today screen.
enum Concern: String, CaseIterable, Identifiable {
    case development, sleep, feeding, crying, growth, memories
    var id: String { rawValue }

    var title: String {
        switch self {
        case .development: tr("Is development on track?", "هل نموه طبيعي؟")
        case .sleep: tr("Sleep", "النوم")
        case .feeding: tr("Feeding", "الرضاعة والأكل")
        case .crying: tr("Crying & soothing", "البكاء والتهدئة")
        case .growth: tr("Weight & height", "الوزن والطول")
        case .memories: tr("Saving memories", "حفظ الذكريات")
        }
    }

    var symbol: String {
        switch self {
        case .development: "chart.line.uptrend.xyaxis"
        case .sleep: "moon.stars"
        case .feeding: "drop"
        case .crying: "speaker.wave.2"
        case .growth: "ruler"
        case .memories: "photo.on.rectangle"
        }
    }
}

/// App-wide preferences and navigation state, persisted in UserDefaults.
@MainActor
@Observable
final class AppState {
    static let shared = AppState()
    private let defaults = UserDefaults.standard

    var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: "language"); applyLanguage() }
    }
    var units: UnitSystem {
        didSet { defaults.set(units.rawValue, forKey: "units") }
    }
    var parentName: String {
        didSet { defaults.set(parentName, forKey: "parentName") }
    }
    var role: ParentRole {
        didSet { defaults.set(role.rawValue, forKey: "parentRole") }
    }
    var hasOnboarded: Bool {
        didSet { defaults.set(hasOnboarded, forKey: "hasOnboarded2") }
    }
    var selectedBabyURI: String {
        didSet { defaults.set(selectedBabyURI, forKey: "selectedBabyURI") }
    }
    var concerns: Set<String> {
        didSet { defaults.set(Array(concerns), forKey: "concerns") }
    }
    var appleUserID: String? {
        didSet { defaults.set(appleUserID, forKey: "appleUserID") }
    }
    var remindersOn: Bool {
        didSet { defaults.set(remindersOn, forKey: "remindersOn") }
    }
    var firstsLogged: Int {
        didSet { defaults.set(firstsLogged, forKey: "firstsLogged") }
    }

    // Navigation
    var selectedTab: MainTab = .today
    /// A Spotlight result the parent tapped, waiting to be opened.
    var spotlightOpen: String?
    /// Set by the babymeter://poster link (the App Store event): open the poster maker.
    var openPoster = false
    /// Set when this parent just accepted a family invite (shows a welcome note).
    var justJoinedFamily = false
    var paywallReason: PaywallReason?
    var openArticleID: String?
    var showSettings = false
    var showDoctorVisit = false
    var showFoods = false
    /// The phone couldn't save the last change (it is usually full).
    var saveFailed = false
    var showInbox = false
    /// Which part of Memories to show next (something was just shared to it).
    var memoriesPane: MemoriesView.Pane?
    /// A family update to open as soon as the inbox appears (its notification was tapped).
    var inboxOpen: String?
    var showBabySwitcher = false

    /// Bumps whenever the language changes so the whole UI re-renders.
    private(set) var languageVersion = 0

    private init() {
        language = AppLanguage(rawValue: defaults.string(forKey: "language") ?? "") ?? .system
        units = UnitSystem(rawValue: defaults.string(forKey: "units") ?? "") ?? (Locale.current.measurementSystem == .us ? .imperial : .metric)
        parentName = defaults.string(forKey: "parentName") ?? ""
        role = ParentRole(rawValue: defaults.string(forKey: "parentRole") ?? "") ?? .mom
        hasOnboarded = defaults.bool(forKey: "hasOnboarded2")
        selectedBabyURI = defaults.string(forKey: "selectedBabyURI") ?? ""
        concerns = Set(defaults.stringArray(forKey: "concerns") ?? [])
        appleUserID = defaults.string(forKey: "appleUserID")
        remindersOn = defaults.object(forKey: "remindersOn") as? Bool ?? true
        firstsLogged = defaults.integer(forKey: "firstsLogged")
        applyLanguage()
    }

    func applyLanguage() {
        L10n.code = language.resolvedCode
        languageVersion += 1
        if languageVersion > 1 { ShareIntake.inform(after: .milliseconds(300)) }
    }

    var layoutDirection: LayoutDirection { L10n.isArabic ? .rightToLeft : .leftToRight }

    /// "Good morning, Mama" / "صباح الخير يا ماما"
    var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        let base: String
        switch hour {
        case 5..<12: base = tr("Good morning", "صباح الخير")
        case 12..<17: base = tr("Good afternoon", "مساء الخير")
        default: base = tr("Good evening", "مساء الخير")
        }
        let name = parentName.isEmpty ? role.greetingName : parentName
        guard !name.isEmpty else { return base }
        return L10n.isArabic ? "\(base) يا \(name)" : "\(base), \(name)"
    }

    /// The baby the app is showing, for screens that are not handed one (a guide answer, say).
    @MainActor
    var activeBaby: Baby? {
        let ctx = Persistence.shared.viewContext
        if let url = URL(string: selectedBabyURI),
           let id = ctx.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: url),
           let baby = try? ctx.existingObject(with: id) as? Baby, !baby.isDeleted {
            return baby
        }
        let request = NSFetchRequest<Baby>(entityName: "Baby")
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
        request.fetchLimit = 1
        return try? ctx.fetch(request).first
    }

    var displayAuthor: String {
        parentName.isEmpty ? role.title : parentName
    }

    func requirePlus(_ reason: PaywallReason, isPremium: Bool, then action: () -> Void) {
        if isPremium { action() } else { paywallReason = reason }
    }
}

enum MainTab: String, Hashable {
    case today, grow, guide, memories
}

enum PaywallReason: String, Identifiable {
    case onboarding, milestones, guide, growth, memories, sharing, widget, cards, babies, settings, poster, visitReport, film, foods
    var id: String { rawValue }
}
