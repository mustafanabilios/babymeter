import SwiftUI
import Combine
import CoreData
import CloudKit
import RevenueCat

@main
struct BabyMeterApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState.shared
    @State private var store = PlusStore.shared
    private let persistence = Persistence.shared

    init() {
        Purchases.logLevel = .warn
        Purchases.configure(withAPIKey: AppConfig.revenueCatKey)
        // Parents coming from version 1 keep their baby and skip onboarding.
        if LegacyImporter.importIfNeeded(into: Persistence.shared) {
            AppState.shared.hasOnboarded = true
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.managedObjectContext, persistence.viewContext)
                .environment(state)
                .environment(store)
                .task { await store.start() }
        }
    }
}

// MARK: - CloudKit share acceptance

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            Persistence.shared.acceptShare(metadata)
        }
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        Persistence.shared.acceptShare(cloudKitShareMetadata)
    }
}

// MARK: - Root

struct RootView: View {
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: "createdAt", ascending: true)], animation: .default)
    private var babies: FetchedResults<Baby>

    private var activeBaby: Baby? {
        babies.first { $0.objectID.uriRepresentation().absoluteString == state.selectedBabyURI } ?? babies.first
    }

    var body: some View {
        @Bindable var state = state
        Group {
            if !state.hasOnboarded {
                if let baby = babies.first {
                    JoinFamilyView(baby: baby)
                } else {
                    OnboardingFlow()
                }
            } else if let baby = activeBaby {
                MainTabs(baby: baby, babies: Array(babies))
            } else {
                OnboardingFlow()
            }
        }
        .tint(Palette.clay)
        .environment(\.locale, L10n.locale)
        .environment(\.layoutDirection, state.layoutDirection)
        .id(state.languageVersion)
        .paywallHost()
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await refreshAll() }
        }
        .onChange(of: store.isPremium) { _, _ in WidgetBridge.update(baby: activeBaby, isPremium: store.isPremium) }
        .onReceive(NotificationCenter.default.publisher(for: .babyMeterShareAccepted)) { _ in
            Task { await refreshAll() }
        }
        .onOpenURL { url in
            guard url.scheme == "babymeter" else { return }
            switch url.host {
            case "grow": state.selectedTab = .grow
            case "guide": state.selectedTab = .guide
            case "memories": state.selectedTab = .memories
            default: state.selectedTab = .today
            }
        }
        .task { await Account.verify(state: state) }
    }

    private func refreshAll() async {
        await store.refresh()
        WidgetBridge.update(baby: activeBaby, isPremium: store.isPremium)
        await Reminders.reschedule(for: activeBaby, enabled: state.remindersOn)
    }
}

// MARK: - Tabs

struct MainTabs: View {
    @ObservedObject var baby: Baby
    let babies: [Baby]
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        TabView(selection: $state.selectedTab) {
            Tab(tr("Today", "اليوم"), systemImage: "sun.horizon", value: MainTab.today) {
                TodayView(baby: baby, babies: babies)
            }
            Tab(tr("Growth", "النمو"), systemImage: "chart.line.uptrend.xyaxis", value: MainTab.grow) {
                GrowView(baby: baby)
            }
            Tab(tr("Guide", "الدليل"), systemImage: "questionmark.bubble", value: MainTab.guide) {
                GuideView(baby: baby)
            }
            Tab(tr("Memories", "الذكريات"), systemImage: "heart.text.square", value: MainTab.memories) {
                MemoriesView(baby: baby)
            }
        }
    }
}

// MARK: - Joining a shared baby (partner) or restoring from iCloud

struct JoinFamilyView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @State private var name = ""
    @State private var role: ParentRole = .dad

    var body: some View {
        ZStack {
            BreathingBackground()
            ScrollView {
                VStack(spacing: 26) {
                    Spacer(minLength: 40)
                    BabyPhoto(data: baby.photo, name: baby.displayName, key: baby.cacheKey, size: 150)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 5))
                        .shadow(color: Palette.clay.opacity(0.25), radius: 24, y: 10)
                    VStack(spacing: 10) {
                        Text(tr("Welcome to \(baby.displayName)'s little world", "أهلًا بك في عالم \(baby.displayName) الصغير"))
                            .font(.serif(.largeTitle))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Palette.ink)
                        Text(tr("Everything you save here is shared with your family, instantly.", "كل ما تحفظه هنا يُشارك مع عائلتك فورًا."))
                            .font(.body)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Palette.inkSoft)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text(tr("Who are you to \(baby.displayName)?", "من تكون بالنسبة لـ\(baby.displayName)؟"))
                            .font(.headline)
                        HStack(spacing: 8) {
                            ForEach(ParentRole.allCases) { r in
                                Button(r.title) { role = r }
                                    .buttonStyle(ChipStyle(selected: role == r))
                            }
                        }
                        TextField(tr("Your first name (optional)", "اسمك الأول (اختياري)"), text: $name)
                            .textContentType(.givenName)
                            .padding(14)
                            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
                    }
                    .card()
                    Button(tr("Let's go", "هيا بنا")) {
                        state.role = role
                        state.parentName = name.trimmingCharacters(in: .whitespaces)
                        state.selectedBabyURI = baby.objectID.uriRepresentation().absoluteString
                        state.hasOnboarded = true
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
        }
    }
}
