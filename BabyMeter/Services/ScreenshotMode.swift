import Foundation

/// Launch arguments used only by the screenshot workflow (Simulator), never by people:
///   -BMOnboardingStep 3   opens onboarding at that step with sample answers
///   -BMPaywall A|B        opens that paywall with sample prices
///   env BM_PHOTOS=/a.jpg,/b.jpg  sample photos for the personal paywall
enum ScreenshotMode {
    private static let args = ProcessInfo.processInfo.arguments

    private static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: "-\(key)"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static let onboardingStep: Int? = value("BMOnboardingStep").flatMap(Int.init)
    static let paywall: PaywallVariant? = value("BMPaywall").flatMap(PaywallVariant.init(rawValue:))
    static let scrollToEnd = args.contains("-BMScrollEnd")
    static var isActive: Bool { onboardingStep != nil || paywall != nil }

    static let photos: [Data] = (ProcessInfo.processInfo.environment["BM_PHOTOS"] ?? "")
        .split(separator: ",")
        .compactMap { try? Data(contentsOf: URL(fileURLWithPath: String($0))) }

    static let sampleName = "Osama"

    /// Sample prices so the paywalls render in the Simulator, where no store products load.
    static func price(_ plan: PlanKind) -> String? {
        guard isActive else { return nil }
        switch plan {
        case .annual: return "$19.99"
        case .monthly: return "$2.99"
        case .lifetime: return "$49.99"
        }
    }
}
