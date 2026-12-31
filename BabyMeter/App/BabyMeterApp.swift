import SwiftUI
import BackgroundTasks
import Combine
import CoreData
import CloudKit
import CoreSpotlight
import TipKit
import RevenueCat
import UserNotifications

@main
struct BabyMeterApp: App {
    /// The storybook opening plays on every cold launch (never in the screenshot workflow).
    @State private var showSplash = !ScreenshotMode.isActive || ScreenshotMode.splashDemo
    /// The app's screens are built only once the splash is up, so the first frame is instant.
    @State private var rootReady = ScreenshotMode.isActive && !ScreenshotMode.splashDemo
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var state = AppState.shared
    @State private var store = PlusStore.shared
    private let persistence = Persistence.shared
    @Environment(\.scenePhase) private var phase

    init() {
        StoryAppearance.apply()
        if !ScreenshotMode.isActive { try? Tips.configure([.displayFrequency(.immediate)]) }
        Purchases.logLevel = .warn
        Purchases.configure(withAPIKey: AppConfig.revenueCatKey)
        // Parents coming from version 1 keep their baby and skip onboarding.
        if LegacyImporter.importIfNeeded(into: Persistence.shared) {
            AppState.shared.hasOnboarded = true
        }
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if rootReady {
                    RootView()
                        .environment(\.managedObjectContext, persistence.viewContext)
                        .environment(state)
                        .environment(store)
                        .task { await store.start() }
                }
                if showSplash {
                    SplashView(onReady: { rootReady = true }) { showSplash = false }
                        .environment(\.layoutDirection, state.layoutDirection)
                        .zIndex(1)
                }
            }
            // Widget links are handled here, not in RootView, so a cold launch from a widget
            // still lands on the right tab while the splash plays.
            .onOpenURL { url in
                guard url.scheme == "babymeter" else { return }
                switch url.host {
                case "grow": state.selectedTab = .grow
                case "guide": state.selectedTab = .guide
                case "memories": state.selectedTab = .memories
                case "poster":
                    state.selectedTab = .memories
                    state.openPoster = true
                case "visit":
                    state.selectedTab = .today
                    state.showDoctorVisit = true
                case "foods":
                    state.selectedTab = .today
                    state.showFoods = true
                default: state.selectedTab = .today
                }
            }
            // A moment, first or guide answer tapped in iPhone search.
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                if let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String {
                    state.spotlightOpen = id
                }
            }
        }
        .onChange(of: phase) { _, new in if new == .background { FamilyCheck.schedule(); FamilySender.finishSending() } }
        // A safety net for days when iCloud's own wake-up doesn't come.
        .backgroundTask(.appRefresh(FamilyCheck.id)) {
            await FamilyCheck.schedule()
            await ShareIntake.run(background: true)
            _ = await FamilyRefresh.run(timeout: .seconds(20))
            await FamilyActivity.receive(timeout: .milliseconds(10))
        }
    }
}

/// Asks iOS for a quiet moment in the background to look for the family's additions.
enum FamilyCheck {
    static let id = "com.superapp.babymeter.family"

    @MainActor
    static func schedule() {
        guard !ScreenshotMode.isActive else { return }
        let request = BGAppRefreshTaskRequest(identifier: id)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}

// MARK: - CloudKit share acceptance

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // CloudKit wakes the app with silent pushes when the partner changes something.
        application.registerForRemoteNotifications()
        UNUserNotificationCenter.current().delegate = self
        FamilyActivity.shared.start()
        Task { @MainActor in FamilyInbox.shared.start() }
        Task { @MainActor in ShareIntake.start() }
        Task { @MainActor in SyncStatus.shared.start() }
        return true
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        let alert = FamilyPush.isAlert(userInfo)
        guard application.applicationState != .active else {
            if alert { Task { @MainActor in _ = await FamilyRefresh.run() } }
            completionHandler(.newData)
            return
        }
        Task { @MainActor in
            if alert {
                // This push came for the family's alert, not for the sync engine: ask it to look.
                let outcome = await FamilyRefresh.run(timeout: .seconds(20))
                await FamilyActivity.receive(timeout: .milliseconds(10))
                if outcome == .synced { await FamilyPush.withdraw() }
            } else {
                await FamilyActivity.receive()
            }
            completionHandler(.newData)
        }
    }

    // Family updates show as a banner even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        // iCloud's short alert: the app is open and already fetching, so only the full one shows.
        notification.request.content.categoryIdentifier == FamilyPush.category ? [] : [.banner, .list, .sound, .badge]
    }

    // Tapping a family update opens the very thing it is about.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        guard let id = info["family"] as? String else {
            if response.notification.request.content.categoryIdentifier == FamilyPush.category {
                await MainActor.run { AppState.shared.selectedTab = .memories }
                _ = await FamilyRefresh.run()
            }
            return
        }
        let uri = info["babyURI"] as? String
        await MainActor.run {
            let state = AppState.shared
            if let uri { state.selectedBabyURI = uri }
            FamilyInbox.shared.refresh()
            guard let update = FamilyInbox.shared.update(id: id) else { state.showInbox = true; return }
            FamilyInbox.shared.markSeen(update)
            switch update.destination {
            case .open: state.inboxOpen = id; state.showInbox = true
            case .visit: state.showDoctorVisit = true
            case .growth: state.selectedTab = .grow
            case .today: state.selectedTab = .today
            case .foods: state.showFoods = true
            }
        }
    }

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
            if let variant = ScreenshotMode.paywall {
                PaywallView(reason: .settings, babyName: ScreenshotMode.sampleName,
                            photo: ScreenshotMode.photos.last) { _ = variant }
            } else if ScreenshotMode.onboardingStep != nil {
                OnboardingFlow()
            } else if ScreenshotMode.demoTab != nil {
                if let baby = babies.first {
                    switch ScreenshotMode.demoScreen {
                    case "story": MomentStoryScreen(baby: baby, selection: .constant(nil))
                    case "poster": PosterSheet(baby: baby)
                    case "play": PlayIdeasView(baby: baby)
                    case "family": SettingsView(baby: baby, babies: Array(babies))
                    case "search": SearchView(baby: baby, initialQuery: ScreenshotMode.searchQuery)
                    case "visit": DoctorVisitView(baby: baby)
                    case "report": ReportDemo(baby: baby)
                    case "foods", "food", "foodlist", "foodallergens", "foodreaction": FirstTastesView(baby: baby)
                    case "studio": FilmStudio(baby: baby, startStyle: ScreenshotMode.filmStyle.flatMap(FilmStyle.init(rawValue:)) ?? .cinema)
                    case "shareform": ShareFormDemo(baby: baby)
                    case "shareout": ShareOutDemo(baby: baby)
                    case "notices": NoticeCheckView(baby: baby)
                    case "filmtest": FilmTestView(baby: baby)
                    case "whatsnew": WhatsNewView()
                    case "inbox": FamilyInboxView(baby: baby).task { FamilyInbox.shared.refresh() }
                    default: MainTabs(baby: baby, babies: Array(babies))
                    }
                } else { Palette.linen.ignoresSafeArea() }
            } else if !state.hasOnboarded {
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
        .task {
            if ScreenshotMode.realRun == "seed" {
                ScreenshotMode.seedDemo(into: .shared)
                state.hasOnboarded = true
            }
            guard let tab = ScreenshotMode.demoTab else { return }
            ScreenshotMode.seedDemo(into: .shared)
            state.selectedTab = tab
        }
        .overlay(alignment: .top) { CelebrationOverlay() }
        .tint(Palette.clay)
        .reviewPromptHost()
        .environment(\.locale, L10n.locale)
        .environment(\.layoutDirection, state.layoutDirection)
        .id(state.languageVersion)
        .paywallHost()
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await ShareIntake.run() }
            Task { await refreshAll() }
            Task { await FamilyPush.withdraw(); await FamilyPush.update() }
        }
        .onChange(of: state.languageVersion) { _, _ in Task { await FamilyPush.update() } }
        .onChange(of: store.isPremium) { _, _ in
            WidgetBridge.update(baby: activeBaby, isPremium: store.isPremium)
            ShareIntake.inform()
        }
        .onChange(of: state.selectedBabyURI) { _, _ in ShareIntake.inform() }
        .onReceive(NotificationCenter.default.publisher(for: .babyMeterShareAccepted)) { note in
            Task {
                await refreshAll()
                if note.object != nil {
                    state.justJoinedFamily = true
                    _ = await Reminders.requestPermission()
                }
            }
        }
        .onChange(of: babies.count, initial: true) { _, _ in
            showFamilyBaby()
            Task { await FamilyPush.update() }
        }
        .task(id: state.displayAuthor) {
            FamilyActivity.myAuthor = state.displayAuthor
            FamilyInbox.shared.refresh()
        }
        .task { await ShareIntake.run() }
        .task { await Account.verify(state: state) }
    }

    /// Shows a baby shared with this parent the first time it is on this phone, however long after the invite it
    /// arrives. Otherwise a parent who already had their own copy stays on it, and what they add reaches nobody.
    private func showFamilyBaby() {
        guard !ScreenshotMode.isActive else { return }
        var met = Set(UserDefaults.standard.stringArray(forKey: "family.met") ?? [])
        let new = babies.map { ($0, $0.objectID.uriRepresentation().absoluteString) }
            .filter { Persistence.shared.isParticipant($0.0) && !met.contains($0.1) }
        guard let joined = new.last else { return }
        met.formUnion(new.map(\.1))
        UserDefaults.standard.set(Array(met), forKey: "family.met")
        state.selectedBabyURI = joined.1
    }

    private func refreshAll() async {
        await store.refresh()
        WidgetBridge.update(baby: activeBaby, isPremium: store.isPremium)
        await Reminders.reschedule(for: activeBaby, enabled: state.remindersOn)
        SpotlightIndex.update(babies: Array(babies))
    }
}

// MARK: - Tabs

struct MainTabs: View {
    @ObservedObject var baby: Baby
    let babies: [Baby]
    @Environment(AppState.self) private var state
    @State private var visited: Set<MainTab> = [.today]
    @State private var showSearch = false
    @State private var spotlightTarget: SearchTarget?
    @State private var showWhatsNew = false
    @Namespace private var searchZoom

    var body: some View {
        @Bindable var state = state
        ZStack(alignment: .bottom) {
            // One still sheet of paper under every tab. While pages cross-fade (and scale and blur),
            // this keeps the paper showing through instead of the bare white window.
            PaperBackground()
            ZStack {
                ForEach(MainTab.allCases) { tab in
                    // The selected tab always renders, even if it was chosen before this view appeared
                    // (a notification tap at launch, or the screenshot demo).
                    if visited.contains(tab) || tab == state.selectedTab {
                        let active = tab == state.selectedTab
                        page(tab)
                            .environment(\.pageIsActive, active)
                            .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: 78) }
                            .opacity(active ? 1 : 0)
                            .allowsHitTesting(active)
                            .accessibilityHidden(!active)
                            .zIndex(active ? 1 : 0)
                    }
                }
            }
            HStack(spacing: 10) {
                FluidTabBar(selection: $state.selectedTab)
                SearchOrb { Haptics.select(); showSearch = true }
                    .matchedTransitionSource(id: "search", in: searchZoom)
                    .popoverTip(SearchTip(), arrowEdge: .bottom)
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        .fullScreenCover(isPresented: $showSearch) {
            SearchView(baby: baby)
                .navigationTransition(.zoom(sourceID: "search", in: searchZoom))
        }
        .searchDestinations($spotlightTarget, baby: baby)
        .task(id: baby.moments?.count ?? 0) { SearchTip.savedMoments = baby.moments?.count ?? 0 }
        .onChange(of: state.spotlightOpen, initial: true) { _, id in
            guard let id else { return }
            state.spotlightOpen = nil
            guard let found = SpotlightIndex.target(for: id, babies: babies) else { return }
            if let other = found.baby, other != baby {
                state.selectedBabyURI = other.objectID.uriRepresentation().absoluteString
            }
            showSearch = false
            Task {
                try? await Task.sleep(for: .milliseconds(450))
                spotlightTarget = found.target
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .onChange(of: state.selectedTab) { _, tab in visited.insert(tab) }
        .task {
            // Build the other tabs one by one while the parent is still looking at the first,
            // so the first tap on each one opens a page that is already there.
            Haptics.warmUp()
            guard !ScreenshotMode.isActive else { return }
            try? await Task.sleep(for: .seconds(2.2))
            for tab in [MainTab.memories, .grow, .guide] where !visited.contains(tab) {
                guard !Task.isCancelled else { return }
                visited.insert(tab)
                try? await Task.sleep(for: .milliseconds(650))
            }
        }
        .sheet(isPresented: $state.showSettings) {
            SettingsView(baby: baby, babies: babies)
        }
        .sheet(isPresented: $state.showDoctorVisit) {
            DoctorVisitView(baby: baby)
        }
        .sheet(isPresented: $state.showFoods) { FirstTastesView(baby: baby) }
        .alert(tr("That wasn't saved", "لم يُحفظ ذلك"), isPresented: $state.saveFailed) {
            Button(tr("OK", "حسنًا"), role: .cancel) {}
        } message: {
            Text(tr("Your iPhone may be out of storage. Free some space and try again.", "ربما امتلأت مساحة الآيفون. أفرغ بعض المساحة ثم حاول مجددًا."))
        }
        .sheet(isPresented: $state.showInbox) { FamilyInboxView(baby: baby) }
        .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
        .task {
            // After an update: once, when the splash has gone.
            guard ReleaseNotes.shouldShow(hasOnboarded: state.hasOnboarded) else { return }
            try? await Task.sleep(for: .seconds(1.6))
            showWhatsNew = true
        }
        .sheet(isPresented: $state.showBabySwitcher) {
            BabySwitcherSheet(current: baby, babies: babies)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func page(_ tab: MainTab) -> some View {
        switch tab {
        case .today: TodayView(baby: baby, babies: babies)
        case .grow: GrowView(baby: baby)
        case .guide: GuideView(baby: baby)
        case .memories: MemoriesView(baby: baby)
        }
    }
}

// MARK: - Choosing a baby

struct BabySwitcherSheet: View {
    @ObservedObject var current: Baby
    let babies: [Baby]
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing: ObjectSheet<Baby>?
    @State private var adding = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(Array(babies.enumerated()), id: \.element.objectID) { index, b in
                        let isCurrent = b == current
                        Button {
                            Haptics.select()
                            withAnimation(Motion.fluid) {
                                state.selectedBabyURI = b.objectID.uriRepresentation().absoluteString
                            }
                            dismiss()
                        } label: {
                            HStack(spacing: 14) {
                                BabyPhoto(data: b.photo, name: b.displayName, key: b.cacheKey, size: 56)
                                    .overlay(Circle().strokeBorder(isCurrent ? Palette.clay : .clear, lineWidth: 2.5).padding(-4))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(b.displayName).font(.serif(.title3)).foregroundStyle(Palette.ink)
                                    Text(b.age.text).font(.subheadline).foregroundStyle(Palette.inkSoft)
                                    if Persistence.shared.isParticipant(b) {
                                        Label(tr("Shared with the family", "مشترك مع العائلة"), systemImage: "person.2.fill")
                                            .font(.caption.weight(.semibold)).foregroundStyle(Palette.sage)
                                    }
                                }
                                Spacer()
                                Button { editing = ObjectSheet(b) } label: {
                                    Image(systemName: "pencil")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Palette.clay)
                                        .frame(width: 36, height: 36)
                                        .background(Palette.claySoft, in: Circle())
                                }
                                .buttonStyle(.pressable)
                                .accessibilityLabel(tr("Edit \(b.displayName)", "تعديل \(b.displayName)"))
                            }
                            .card(padding: 14, fill: isCurrent ? Palette.claySoft.opacity(0.5) : Palette.surface)
                        }
                        .buttonStyle(.pressable)
                        .reveal(index)
                    }
                    Button {
                        state.requirePlus(.babies, isPremium: store.isPremium) { adding = true }
                    } label: {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                                    .foregroundStyle(Palette.clay.opacity(0.6))
                                Image(systemName: "plus").font(.headline).foregroundStyle(Palette.clay)
                            }
                            .frame(width: 56, height: 56)
                            Text(tr("Add another baby", "أضف طفلًا آخر"))
                                .font(.headline)
                                .foregroundStyle(Palette.ink)
                            Spacer()
                            if !store.isPremium { PlusBadge() }
                        }
                        .card(padding: 14)
                    }
                    .buttonStyle(.pressable)
                    .reveal(babies.count)
                }
                .padding(Metrics.pad)
            }
            .screenBackground()
            .navigationTitle(tr("Your babies", "أطفالك"))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editing) { item in BabyProfileEditor(baby: item.object) }
            .sheet(isPresented: $adding) { BabyProfileEditor(baby: nil) }
        }
        .paywallHost()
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
