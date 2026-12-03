import SwiftUI

struct DashboardView: View {
    @Bindable var baby: Baby
    var babies: [Baby]
    var onSelectBaby: (Baby) -> Void
    var onBabyAdded: (Baby) -> Void

    @AppStorage(AppStorageKey.unitSystem) private var unitSystemRaw = UnitSystem.metric.rawValue
    @State private var store = StoreManager.shared
    @State private var showAddBaby = false
    @State private var selectedMilestone: Milestone?

    private var unitSystem: UnitSystem { UnitSystem(rawValue: unitSystemRaw) ?? .metric }
    private var ageMonths: Double { AgeFormatter.ageInMonths(for: baby.dateOfBirth) }
    private var achievedIds: Set<String> { Set(baby.milestoneEvents.map(\.milestoneId)) }
    private var summary: MilestoneProgressSummary {
        MilestoneProgress.summary(ageMonths: ageMonths, events: baby.milestoneEvents)
    }
    private var overdue: Milestone? {
        MilestoneSeedData.overdue(ageMonths: ageMonths, achievedIds: achievedIds).first
    }
    private var latestLog: GrowthLog? {
        baby.growthLogs.sorted { $0.date > $1.date }.first
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DashboardGreetingRow(baby: baby, onAddBaby: { showAddBaby = true })
                    heroBlock
                    DailyCheckInCard(baby: baby)
                    glanceSection
                    comingNextSection
                    EncouragementCard(baby: baby)
                    if let overdue {
                        RedFlagBanner(babyName: baby.name, overdueMilestone: overdue)
                    }
                    GrowthSummaryCard(latestLog: latestLog, ageMonths: ageMonths, unitSystem: unitSystem)
                    ParentTipDashboardCard(baby: baby)
                    featureLinks
                }
                .padding(20)
            }
            .background(dashboardBackground)
            .navigationBarHidden(true)
            .sheet(item: $selectedMilestone) { milestone in
                MilestoneDetailSheet(baby: baby, milestone: milestone)
            }
        }
        .sheet(isPresented: $showAddBaby) {
            AddBabyView(onCreated: onBabyAdded)
        }
    }

    private var heroBlock: some View {
        VStack(spacing: 6) {
            Text("\(baby.name) is growing 🌿")
                .font(.bmHeading(28))
                .foregroundStyle(BMColor.textPrimary)
                .multilineTextAlignment(.center)
            BabyHeroCarousel(babies: babies, activeBaby: baby, onSelectBaby: onSelectBaby)
        }
        .frame(maxWidth: .infinity)
    }

    private var glanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("At a Glance")
                .font(.bmHeading(18))
                .foregroundStyle(BMColor.textPrimary)
            NavigationLink {
                MilestoneProgressPage(baby: baby)
            } label: {
                AtAGlanceCard(baby: baby, summary: summary)
            }
            .buttonStyle(.plain)
        }
    }

    private var comingNextSection: some View {
        ComingNextStrip(
            baby: baby,
            milestones: MilestoneSeedData.comingUp(ageMonths: ageMonths, limit: 5),
            onSelect: { selectedMilestone = $0 }
        )
    }

    private var dashboardBackground: some View {
        ZStack(alignment: .top) {
            BMColor.background
            LinearGradient(
                colors: [baby.theme.accentColor.opacity(0.16), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 300)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var featureLinks: some View {
        VStack(spacing: 12) {
            if store.hasPremiumAccess {
                NavigationLink { AskNurseView(baby: baby) } label: {
                    FeatureNavCard(title: "Ask the Nurse", subtitle: "Get a grounded, gentle answer", icon: "bubble.left.and.bubble.right.fill", tint: BMColor.lavender)
                }
                NavigationLink { GrowthStoryView(baby: baby) } label: {
                    FeatureNavCard(title: "Growth Story", subtitle: "This month's recap", icon: "sparkles.rectangle.stack", tint: baby.theme.accentColor)
                }
                NavigationLink { NutritionView() } label: {
                    FeatureNavCard(title: "Nutrition & Weaning", subtitle: "Guidance by age", icon: "fork.knife", tint: BMColor.sage)
                }
            } else {
                PremiumLockedCard(title: "Ask the Nurse", subtitle: "Get a grounded, gentle answer", icon: "bubble.left.and.bubble.right.fill")
                PremiumLockedCard(title: "Growth Story", subtitle: "This month's recap", icon: "sparkles.rectangle.stack")
                PremiumLockedCard(title: "Nutrition & Weaning", subtitle: "Guidance by age", icon: "fork.knife")
            }
        }
    }
}
