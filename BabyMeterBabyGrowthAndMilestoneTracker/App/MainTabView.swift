import SwiftUI
import SwiftData

enum MainTab: String, CaseIterable, Hashable {
    case home = "Home"
    case timeline = "Timeline"
    case family = "You & Baby"
}

private enum GlobalAddDestination: Identifiable {
    case moment, checkIn, diary, milestone
    var id: Self { self }
}

struct MainTabView: View {
    let babies: [Baby]
    @AppStorage(AppStorageKey.selectedBabyID) private var selectedBabyIDRaw = ""
    @AppStorage(AppStorageKey.milestoneRemindersEnabled) private var milestoneRemindersEnabled = true
    @AppStorage("selectedRootTab") private var selectedTab: MainTab = .home
    @AppStorage("didShowPaywallAfterFirstMomentDuringTrial") private var didShowTrialMomentPaywall = false
    @Environment(\.scenePhase) private var scenePhase
    @Query private var timelineMoments: [TimelineMoment]
    @State private var showTrialMomentPaywall = false
    @State private var showAddMenu = false
    @State private var addDestination: GlobalAddDestination?

    private var baby: Baby { babies.first(where: { $0.id.uuidString == selectedBabyIDRaw }) ?? babies[0] }
    private var storyCount: Int { timelineMoments.filter { $0.babyID == baby.id && !$0.isHidden }.count }

    var body: some View {
        rootDestinations
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CustomTabBar(selectedTab: $selectedTab, isAddMenuPresented: $showAddMenu, tint: baby.theme.accentColor)
        }
        .tint(baby.theme.accentColor)
        .sheet(isPresented: $showAddMenu) { addMenu }
        .sheet(item: $addDestination) { destination in addView(destination) }
        .task(id: baby.id) { await refreshForBaby() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { WidgetSnapshotStore.write(baby: baby, storyCount: storyCount) } }
        .onChange(of: storyCount, handleStoryCountChange)
        .fullScreenCover(isPresented: $showTrialMomentPaywall) { PaywallView(showsCurrentTrial: true, sourceEvent: "paywall_shown_after_first_moment_trial") }
        .onChange(of: baby.themeID) { _, _ in WidgetSnapshotStore.write(baby: baby, storyCount: storyCount) }
        .onOpenURL { url in if url.scheme == "babymeter" { selectedBabyIDRaw = baby.id.uuidString } }
    }

    private var rootDestinations: some View {
        ZStack {
            rootDestination(.home) {
                TodayView(baby: baby, babies: babies, onSelectBaby: selectBaby, onBabyAdded: selectBaby, onShowTimeline: { selectedTab = .timeline })
            }
            rootDestination(.timeline) { TimelineView(baby: baby) }
            rootDestination(.family) {
                SettingsView(baby: baby, babies: babies, onSelectBaby: selectBaby, onBabyAdded: selectBaby)
            }
        }
    }

    private func rootDestination<Content: View>(_ tab: MainTab, @ViewBuilder content: () -> Content) -> some View {
        content()
            .opacity(selectedTab == tab ? 1 : 0)
            .allowsHitTesting(selectedTab == tab)
            .accessibilityHidden(selectedTab != tab)
            .zIndex(selectedTab == tab ? 1 : 0)
    }

    private var addMenu: some View {
        AddActionMenu(
            tint: baby.theme.accentColor,
            onAddMoment: { open(.moment) },
            onAddDailyCheckIn: { open(.checkIn) },
            onAddDiaryEntry: { open(.diary) },
            onAddMilestone: { open(.milestone) }
        )
    }

    @ViewBuilder
    private func addView(_ destination: GlobalAddDestination) -> some View {
        switch destination {
        case .moment: AddMomentView(baby: baby, initialMode: .moment)
        case .checkIn: NavigationStack { DailyCheckInEditor(baby: baby, checkIn: nil) }
        case .diary: DiaryEditorView(baby: baby)
        case .milestone: MilestoneLogForm(baby: baby)
        }
    }

    private func open(_ destination: GlobalAddDestination) {
        guard addDestination == nil else { return }
        showAddMenu = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            addDestination = destination
        }
    }

    private func refreshForBaby() async {
        WidgetSnapshotStore.write(baby: baby, storyCount: storyCount)
        guard milestoneRemindersEnabled else { return }
        let status = await MilestoneNotificationManager.shared.currentAuthorizationStatus()
        guard status == .authorized || status == .provisional else { return }
        await MilestoneNotificationManager.shared.refreshReminders(for: baby, enabled: true)
    }

    private func handleStoryCountChange(_ oldValue: Int, _ newValue: Int) {
        WidgetSnapshotStore.write(baby: baby, storyCount: storyCount)
        guard oldValue == 0, newValue == 1, !didShowTrialMomentPaywall, StoreManager.shared.isAppleTrialActive else { return }
        didShowTrialMomentPaywall = true
        selectedTab = .timeline
        Task { try? await Task.sleep(for: .milliseconds(650)); showTrialMomentPaywall = true }
    }

    private func selectBaby(_ value: Baby) { selectedBabyIDRaw = value.id.uuidString }
}
