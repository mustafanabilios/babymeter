import SwiftUI

struct LogView: View {
    @Bindable var baby: Baby
    @AppStorage(AppStorageKey.unitSystem) private var unitSystemRaw = UnitSystem.metric.rawValue
    @State private var store = StoreManager.shared
    @State private var showGrowthForm = false
    @State private var showMilestoneForm = false
    @State private var showTeethingForm = false

    private var unitSystem: UnitSystem { UnitSystem(rawValue: unitSystemRaw) ?? .metric }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    progressSection
                    DiaryCard(baby: baby)
                    growthSection
                    milestoneSection
                    teethingSection
                    memoriesSection
                }
                .padding(20)
            }
            .background(BMColor.background)
            .navigationTitle("Log")
        }
        .sheet(isPresented: $showGrowthForm) { GrowthEntryForm(baby: baby, unitSystem: unitSystem) }
        .sheet(isPresented: $showMilestoneForm) { MilestoneLogForm(baby: baby) }
        .sheet(isPresented: $showTeethingForm) { TeethingLogForm(baby: baby) }
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Progress")
                .font(.bmHeading(18))
                .foregroundStyle(BMColor.textPrimary)
            NavigationLink {
                MilestoneProgressPage(baby: baby)
            } label: {
                progressCard
            }
            .buttonStyle(.plain)
        }
    }

    private var progressCard: some View {
        let summary = MilestoneProgress.summary(for: baby)
        let subtitle = summary.hasMilestonesDue
            ? "\(summary.achievedCount) of \(summary.dueCount) logged for \(baby.possessivePronoun) age"
            : "\(baby.name)'s first milestones are just ahead"
        return HStack(spacing: 14) {
            MilestoneRingView(percent: summary.percent, colors: baby.theme.colors, size: 58, lineWidth: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(baby.name)'s milestone journey")
                    .font(.bmBodyMedium(15))
                    .foregroundStyle(BMColor.textPrimary)
                Text(subtitle)
                    .font(.bmBody(12))
                    .foregroundStyle(BMColor.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(BMColor.textSecondary.opacity(0.7))
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var growthSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "Growth", actionTitle: "Add Entry") { showGrowthForm = true }
            GrowthChartsView(baby: baby, unitSystem: unitSystem)
        }
    }

    private var milestoneSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "Milestones & Events", actionTitle: "Log One") { showMilestoneForm = true }
            let recent = baby.milestoneEvents.sorted { $0.achievedDate > $1.achievedDate }.prefix(5)
            if recent.isEmpty {
                Text("Log first smiles, first steps, first words — anything worth remembering.")
                    .font(.bmBody(13))
                    .foregroundStyle(BMColor.textSecondary)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(recent)) { event in
                        milestoneRow(event)
                    }
                }
            }
        }
    }

    private var teethingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "Teething", actionTitle: "Log a Tooth") { showTeethingForm = true }
            Text("\(baby.teethingRecords.count) of \(TeethingData.totalPrimaryTeethCount) primary teeth logged.")
                .font(.bmBody(13))
                .foregroundStyle(BMColor.textSecondary)
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    @ViewBuilder
    private var memoriesSection: some View {
        if store.hasPremiumAccess {
            PhotoMemoriesSection(baby: baby)
        } else {
            PremiumLockedCard(title: "Photo Memories", subtitle: "A keepsake album for every moment", icon: "photo.stack.fill")
        }
    }

    private func sectionHeader(title: String, actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title).font(.bmHeading(18)).foregroundStyle(BMColor.textPrimary)
            Spacer()
            Button(action: action) {
                Text(actionTitle).font(.bmBodyMedium(13)).foregroundStyle(BMColor.coral)
            }
        }
    }

    private func milestoneRow(_ event: MilestoneEvent) -> some View {
        HStack {
            Image(systemName: "checkmark.seal.fill").foregroundStyle(BMColor.sage)
            Text(MilestoneSeedData.milestone(for: event.milestoneId)?.description ?? event.note ?? "Custom milestone")
                .font(.bmBody(14))
            Spacer()
            Text(event.achievedDate.formatted(date: .abbreviated, time: .omitted))
                .font(.bmBody(11))
                .foregroundStyle(BMColor.textSecondary)
        }
        .padding(12)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
    }
}
