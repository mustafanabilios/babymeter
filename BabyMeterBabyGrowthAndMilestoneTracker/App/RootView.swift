import SwiftUI
import SwiftData

struct RootView: View {
    @Query(sort: \Baby.createdAt) private var babies: [Baby]
    @AppStorage(AppStorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = false
    @AppStorage(AppStorageKey.theme) private var themeRaw = AppTheme.system.rawValue
    @AppStorage("revenueCatEntitlementMigrationVersion") private var entitlementMigrationVersion = 0
    @State private var showMandatoryPaywall = false
    @State private var checkedEntitlement = false

    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .system }

    var body: some View {
        Group {
            if hasCompletedOnboarding, !babies.isEmpty {
                MainTabView(babies: babies)
            } else {
                OnboardingContainerView { hasCompletedOnboarding = true }
            }
        }
        .preferredColorScheme(colorScheme)
        .task(id: hasCompletedOnboarding) { await evaluateMandatoryPaywall() }
        .fullScreenCover(isPresented: $showMandatoryPaywall) {
            PaywallView(isMandatory: true, sourceEvent: "paywall_shown_existing_user_migration")
        }
    }

    private func evaluateMandatoryPaywall() async {
        guard hasCompletedOnboarding, !babies.isEmpty else { return }
        await StoreManager.shared.refreshEntitlements()
        checkedEntitlement = true
        entitlementMigrationVersion = 1
        showMandatoryPaywall = !StoreManager.shared.paidEntitlementActive
    }

    private var colorScheme: ColorScheme? {
        switch theme {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}
