import SwiftUI

enum MilestoneProgressFilter: String, CaseIterable, Identifiable {
    case all, achieved, upcoming

    var id: String { rawValue }

    var title: String { UserFacingLabel.resolve("milestone.filter.\(rawValue)", context: "milestone filter") }
}

/// The baby's full milestone journey as a warm vertical timeline.
struct MilestoneProgressPage: View {
    var baby: Baby
    @State private var filter: MilestoneProgressFilter
    @State private var selectedItem: MilestoneProgressItem?

    init(baby: Baby, initialFilter: MilestoneProgressFilter = .all) {
        self.baby = baby
        _filter = State(initialValue: initialFilter)
    }

    private var ageMonths: Double { AgeFormatter.ageInMonths(for: baby.dateOfBirth) }

    private var allItems: [MilestoneProgressItem] {
        MilestoneProgress.items(ageMonths: ageMonths, events: baby.milestoneEvents)
    }

    private var summary: MilestoneProgressSummary {
        MilestoneProgress.summary(ageMonths: ageMonths, events: baby.milestoneEvents)
    }

    private var visibleItems: [MilestoneProgressItem] {
        switch filter {
        case .all: return allItems
        case .achieved: return allItems.filter { $0.status.isAchieved }
        case .upcoming: return allItems.filter { $0.status.isStillToCome }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                visualization
                timelineSection
            }
            .padding(20)
        }
        .background(BMColor.background)
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedItem) { item in
            MilestoneDetailSheet(baby: baby, milestone: item.milestone)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(baby.name)'s Progress")
                .font(.bmHeading(28))
                .foregroundStyle(BMColor.textPrimary)
            Text("A beautiful journey of growth 💚")
                .font(.bmBody(14))
                .foregroundStyle(BMColor.textSecondary)
        }
    }

    private var visualization: some View {
        let items = allItems
        return VStack(spacing: 14) {
            MilestoneProgressOverviewCard(
                baby: baby,
                summary: summary,
                tallies: MilestoneProgressStats.tallies(items)
            )
            MilestoneDomainChart(
                baby: baby,
                breakdown: MilestoneProgressStats.domainBreakdown(items)
            )
            MilestoneJourneyChart(
                baby: baby,
                ageMonths: ageMonths,
                points: MilestoneProgressStats.mapPoints(items)
            )
        }
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(
                title: "Timeline",
                subtitle: "Tap any milestone to see what it means and log it when it happens."
            )
            filterPills
            timeline
        }
        .padding(.top, 4)
    }

    private var filterPills: some View {
        HStack(spacing: 6) {
            ForEach(MilestoneProgressFilter.allCases) { option in
                let isSelected = option == filter
                Button {
                    withAnimation(.snappy(duration: 0.25)) { filter = option }
                } label: {
                    Text(option.title)
                        .font(.bmBodyMedium(13))
                        .foregroundStyle(isSelected ? .white : BMColor.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            Capsule().fill(isSelected ? baby.theme.accentColor : .clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Capsule().fill(BMColor.cardBackground))
    }

    @ViewBuilder
    private var timeline: some View {
        if visibleItems.isEmpty {
            emptyState
        } else {
            VStack(spacing: 0) {
                ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                    MilestoneTimelineRow(
                        item: item,
                        accentColor: baby.theme.accentColor,
                        isFirst: index == 0,
                        isLast: index == visibleItems.count - 1
                    ) {
                        selectedItem = item
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(filter == .achieved ? "Nothing logged yet" : "Nothing here right now")
                .font(.bmBodyMedium(15))
                .foregroundStyle(BMColor.textPrimary)
            Text(filter == .achieved
                 ? "As you log what \(baby.name) can do, every milestone will appear here as a keepsake."
                 : "New milestones will appear as \(baby.name) grows.")
                .font(.bmBody(13))
                .foregroundStyle(BMColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }
}
