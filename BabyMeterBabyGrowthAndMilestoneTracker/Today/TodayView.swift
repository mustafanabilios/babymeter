import SwiftUI
import SwiftData

struct TodayView: View {
    @Bindable var baby: Baby
    let babies: [Baby]
    let onSelectBaby: (Baby) -> Void
    let onBabyAdded: (Baby) -> Void
    let onShowTimeline: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var timelineMoments: [TimelineMoment]
    @State private var showAddBaby = false
    @State private var addChoice: AddChoice?
    @State private var selectedMilestone: Milestone?
    @State private var selectedMemoryMomentID: UUID?
    @State private var migration = TimelineMigrationCoordinator()
    @State private var saveError = false

    enum AddChoice: Identifiable {
        case quickMoment
        var id: Self { self }
    }

    init(
        baby: Baby,
        babies: [Baby],
        onSelectBaby: @escaping (Baby) -> Void,
        onBabyAdded: @escaping (Baby) -> Void,
        onShowTimeline: @escaping () -> Void = {}
    ) {
        self.baby = baby
        self.babies = babies
        self.onSelectBaby = onSelectBaby
        self.onBabyAdded = onBabyAdded
        self.onShowTimeline = onShowTimeline
    }

    private var progressItems: [MilestoneProgressItem] {
        MilestoneProgress.items(
            ageMonths: AgeFormatter.ageInMonths(for: baby.dateOfBirth),
            events: baby.milestoneEvents
        )
    }

    private var summary: MilestoneProgressSummary { MilestoneProgress.summary(for: baby) }
    private var emergingCount: Int { progressItems.count { $0.status == .inProgress } }
    private var comingCount: Int { progressItems.count { $0.status == .upcoming } }
    private var upcoming: [MilestoneProgressItem] { HomeContentLogic.comingNext(from: progressItems) }
    private var latestMoments: [TimelineMoment] {
        HomeContentLogic.latestMoments(from: timelineMoments, babyID: baby.id)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    babyHero
                    growthCard
                    comingNextSection
                    memoriesSection
                    askCard
                }
                .padding(20)
            }
            .contentMargins(.bottom, 16, for: .scrollContent)
            .background(homeBackground)
            .navigationBarHidden(true)
            .navigationDestination(item: $selectedMemoryMomentID, destination: memoryDestination)
            .sheet(isPresented: $showAddBaby) { AddBabyView(onCreated: onBabyAdded) }
            .sheet(item: $addChoice, content: addDestination)
            .sheet(item: $selectedMilestone) { milestone in
                MilestoneDetailSheet(baby: baby, milestone: milestone)
            }
            .task(id: baby.id) { migration.migrate(baby: baby, context: modelContext) }
            .alert("Couldn’t save milestone", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Nothing was lost. Please try again.")
            }
        }
    }

    private var babyHero: some View {
        VStack(spacing: 8) {
            DashboardGreetingRow(baby: baby, onAddBaby: { showAddBaby = true })
            BabyHeroCarousel(babies: babies, activeBaby: baby, onSelectBaby: onSelectBaby)
            Text(heroAgeLine)
                .font(.bmHeading(24))
                .foregroundStyle(BMColor.textPrimary)
                .multilineTextAlignment(.center)
            Text("Growing through little moments.")
                .font(.bmBody(14))
                .foregroundStyle(BMColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var growthCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Growth at a Glance").font(.bmHeading(22))
            HStack(spacing: 18) {
                MilestoneRingView(
                    percent: summary.percent,
                    colors: baby.theme.colors,
                    size: 88,
                    lineWidth: 10
                )
                VStack(alignment: .leading, spacing: 7) {
                    glanceRow("Logged", count: summary.achievedCount, color: baby.theme.accentColor)
                    glanceRow("Emerging", count: emergingCount, color: BMColor.lavender)
                    glanceRow("Coming up", count: comingCount, color: BMColor.coral)
                }
            }
            Text(summary.hasMilestonesDue ? "\(summary.achievedCount) of \(summary.dueCount) age-relevant milestones logged." : "The first milestones are just ahead.")
                .font(.bmBody(13))
                .foregroundStyle(BMColor.textSecondary)
            NavigationLink { MilestoneProgressPage(baby: baby) } label: {
                Label("View Milestones", systemImage: "arrow.right.circle.fill")
                    .font(.bmBodyMedium(14))
            }
        }
        .padding(18)
        .background(cardWash)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    private var comingNextSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Coming Next").font(.bmHeading(22))
            if upcoming.isEmpty {
                calmMilestoneEmptyState
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(upcoming) { item in milestoneCard(item) }
                    }
                    .animation(.snappy, value: upcoming.map(\.id))
                }
                .contentMargins(.horizontal, 1, for: .scrollContent)
            }
            HStack(spacing: 12) {
                NavigationLink { MilestoneProgressPage(baby: baby) } label: {
                    Text("Show All Milestones")
                }
                NavigationLink { ActivitiesView(baby: baby) } label: {
                    Text("Show Activities")
                }
            }
            .font(.bmBodyMedium(13))
        }
    }

    private func milestoneCard(_ item: MilestoneProgressItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: item.milestone.domain.symbolName)
                .font(.title2)
                .foregroundStyle(baby.theme.accentColor)
            Text(item.milestone.description)
                .font(.bmBodyMedium(15))
                .foregroundStyle(BMColor.textPrimary)
                .lineLimit(3)
            Text(item.milestone.domain.displayName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(baby.theme.accentColor)
            Text("Typically \(item.milestone.ageLabel)")
                .font(.caption)
                .foregroundStyle(BMColor.textSecondary)
            Spacer(minLength: 0)
            HStack {
                Button("Details") { selectedMilestone = item.milestone }
                    .buttonStyle(.bordered)
                Button { markDone(item.milestone) } label: {
                    Label("Done", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .tint(baby.theme.accentColor)
            }
        }
        .padding(16)
        .frame(width: 248, height: 224, alignment: .leading)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
        .accessibilityElement(children: .contain)
    }

    private var memoriesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Memories").font(.bmHeading(22))
            Button { addChoice = .quickMoment } label: {
                HStack {
                    Image(systemName: "plus.circle.fill").font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Add a moment").font(.bmBodyMedium(16))
                        Text("Save a photo, video, note, or tiny detail").font(.bmBody(12)).opacity(0.85)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(16)
                .background(baby.theme.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
            }
            .accessibilityHint("Opens Add Quick Moment")

            memoryComposition

            Button("The whole story") { onShowTimeline() }
                .font(.bmBodyMedium(15))
                .accessibilityHint("Opens the complete Timeline")
        }
        .padding(18)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }

    @ViewBuilder
    private var memoryComposition: some View {
        if latestMoments.isEmpty {
            memoryEmptyState
        } else {
            HStack(alignment: .top, spacing: 12) {
                ForEach(latestMoments) { moment in
                    Button { selectedMemoryMomentID = moment.id } label: {
                        HomeMemoryTile(moment: moment, tint: baby.theme.accentColor)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open moment: \(momentTitle(moment))")
                    .accessibilityHint("Opens this moment in Timeline details")
                }
            }
        }
    }

    private var memoryEmptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.largeTitle)
                .foregroundStyle(baby.theme.accentColor)
            Text("The little moments start here.").font(.bmBodyMedium(15))
            Text("Save one whenever something feels worth keeping.")
                .font(.bmBody(13))
                .foregroundStyle(BMColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }

    private var askCard: some View {
        NavigationLink { AskNurseView(baby: baby) } label: {
            HStack(spacing: 12) {
                Image(systemName: "heart.text.bubble.fill")
                    .font(.title2).foregroundStyle(BMColor.lavender)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Have a question?").font(.bmBody(13)).foregroundStyle(BMColor.textSecondary)
                    Text("Ask OSA").font(.bmHeading(18)).foregroundStyle(BMColor.textPrimary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(BMColor.textSecondary)
            }
            .padding(16)
            .background(BMColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ask OSA")
        .accessibilityHint("Opens the existing baby guidance experience")
    }

    @ViewBuilder
    private func memoryDestination(_ momentID: UUID) -> some View {
        if let moment = timelineMoments.first(where: { $0.id == momentID }) {
            TimelineMomentDetailView(moment: moment, baby: baby)
        }
    }

    private func momentTitle(_ moment: TimelineMoment) -> String {
        let title = moment.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? "A little moment" : title
    }

    @ViewBuilder
    private func addDestination(_ choice: AddChoice) -> some View {
        switch choice {
        case .quickMoment: AddMomentView(baby: baby, initialMode: .moment)
        }
    }

    private var calmMilestoneEmptyState: some View {
        Label("You’ve logged all the milestones for now.", systemImage: "checkmark.seal.fill")
            .font(.bmBody(14))
            .foregroundStyle(BMColor.textSecondary)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BMColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: BMRadius.control))
    }

    private var heroAgeLine: String {
        let age = baby.ageBadgeParts
        let monthWord = age.months == 1 ? "month" : "months"
        let dayWord = age.days == 1 ? "day" : "days"
        return "\(baby.name) is \(age.months) \(monthWord) · \(age.days) \(dayWord)"
    }

    private func glanceRow(_ title: String, count: Int, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).font(.bmBody(13)).foregroundStyle(BMColor.textSecondary)
            Spacer()
            Text("\(count)").font(.bmBodyMedium(14)).foregroundStyle(BMColor.textPrimary)
        }
    }

    private var cardWash: some View {
        ZStack {
            BMColor.cardBackground
            LinearGradient(colors: [baby.theme.accentColor.opacity(0.12), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private var homeBackground: some View {
        LinearGradient(
            colors: [baby.theme.accentColor.opacity(0.14), BMColor.background],
            startPoint: .top,
            endPoint: .center
        ).ignoresSafeArea()
    }

    private func markDone(_ milestone: Milestone) {
        guard !baby.milestoneEvents.contains(where: { $0.milestoneId == milestone.id }) else { return }
        let event = MilestoneEvent(milestoneId: milestone.id)
        withAnimation(.snappy) { baby.milestoneEvents.append(event) }
        do {
            try modelContext.save()
        } catch {
            baby.milestoneEvents.removeAll { $0.id == event.id }
            saveError = true
        }
    }
}

enum HomeEntryRoute: Equatable {
    case askOSA

    var usesExistingAskNurse: Bool { self == .askOSA }
}

enum HomeContentLogic {
    enum MemoryState: Equatable { case empty, single, pair }

    static func comingNext(from items: [MilestoneProgressItem]) -> [MilestoneProgressItem] {
        items.filter {
            if case .upcoming = $0.status { return true }
            return false
        }.prefix(3).map { $0 }
    }

    static func latestMoments(from moments: [TimelineMoment], babyID: UUID) -> [TimelineMoment] {
        moments
            .filter { !$0.isHidden && $0.babyID == babyID && $0.kind == .moment }
            .sorted {
                if $0.date == $1.date { return $0.createdAt > $1.createdAt }
                return $0.date > $1.date
            }
            .prefix(2)
            .map { $0 }
    }

    static func memoryState(count: Int) -> MemoryState {
        if count == 0 { return .empty }
        if count == 1 { return .single }
        return .pair
    }
}

private struct HomeMemoryTile: View {
    @Bindable var moment: TimelineMoment
    let tint: Color
    @State private var image: UIImage?
    @State private var isLoading = true

    private var firstAttachment: MediaAttachment? {
        MediaAttachmentCodec.decode(moment.mediaAttachmentsData).first
    }

    private var title: String {
        let value = moment.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "A little moment" : value
    }

    private var mediaLoadKey: String {
        let attachmentID = firstAttachment?.id.uuidString ?? "legacy"
        return "\(attachmentID)-\(moment.photoFilename ?? "")-\(moment.updatedAt.timeIntervalSinceReferenceDate)-\(moment.legacyPhotoData.count)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            mediaPreview
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.bmBodyMedium(14))
                    .foregroundStyle(BMColor.textPrimary)
                    .lineLimit(2)
                Text(moment.date, style: .date)
                    .font(.caption)
                    .foregroundStyle(BMColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: BMRadius.control).stroke(tint.opacity(0.1)) }
        .shadow(color: .black.opacity(0.055), radius: 9, y: 4)
        .task(id: mediaLoadKey) { await loadThumbnail() }
        .accessibilityElement(children: .combine)
    }

    private var mediaPreview: some View {
        ZStack {
            tint.opacity(0.09)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else if isLoading {
                ProgressView().tint(tint)
            } else {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.title2)
                    .foregroundStyle(tint)
            }
            if firstAttachment?.kind == .video { videoBadge }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1.18, contentMode: .fit)
        .clipped()
        .accessibilityLabel(mediaAccessibilityLabel)
    }

    private var videoBadge: some View {
        Image(systemName: "play.fill")
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background(BMColor.coral, in: Circle())
            .shadow(color: .black.opacity(0.18), radius: 5, y: 2)
            .accessibilityLabel("Video")
    }

    private var mediaAccessibilityLabel: String {
        let type = firstAttachment?.kind == .video ? "Video" : "Photo"
        return "\(type) from \(moment.date.formatted(date: .long, time: .omitted))"
    }

    private func loadThumbnail() async {
        isLoading = true
        image = if let attachment = firstAttachment {
            await MediaAttachmentStore.shared.thumbnail(for: attachment, maxPixels: 520)
        } else {
            await MemoryPhotoStore.shared.thumbnail(
                named: moment.photoFilename,
                legacy: moment.legacyPhotoData,
                maxPixels: 520
            )
        }
        isLoading = false
    }
}
