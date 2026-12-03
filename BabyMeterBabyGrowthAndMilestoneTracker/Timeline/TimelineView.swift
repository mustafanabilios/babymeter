import SwiftUI
import SwiftData

struct TimelineView: View {
    let baby: Baby

    @Environment(\.modelContext) private var context
    @Query private var allMoments: [TimelineMoment]
    @State private var filter: TimelineFilter = .all
    @State private var order: TimelineOrder = .newest
    @State private var search = ""
    @State private var migration = TimelineMigrationCoordinator()
    @FocusState private var searchFocused: Bool

    private let analytics: any AnalyticsTracking = LocalAnalyticsTracker()

    private var items: [TimelineMoment] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return allMoments
            .filter {
                !$0.isHidden && $0.babyID == baby.id && filter.includes($0) &&
                    (query.isEmpty || searchable($0).localizedCaseInsensitiveContains(query))
            }
            .sorted { order == .newest ? $0.date > $1.date : $0.date < $1.date }
    }

    private var groups: [(Date, [TimelineMoment])] {
        let grouped = Dictionary(grouping: items) { item in
            Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: item.date)) ?? item.date
        }
        return grouped.sorted { order == .newest ? $0.key > $1.key : $0.key < $1.key }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                pageHeader
                timelineControls
                timelineContent
            }
            .background(BMColor.background)
            .toolbar(.hidden, for: .navigationBar)
            .task(id: baby.id) {
                analytics.track("timeline_viewed", properties: [:])
                migration.migrate(baby: baby, context: context)
            }
            .onChange(of: search) { _, value in
                if !value.isEmpty { analytics.track("timeline_search_used", properties: [:]) }
            }
            .alert(
                "Timeline needs another try",
                isPresented: Binding(
                    get: { migration.errorMessage != nil },
                    set: { if !$0 { migration.dismissError() } }
                )
            ) {
                Button("Retry") { migration.migrate(baby: baby, context: context) }
                Button("Not now", role: .cancel) { migration.dismissError() }
            } message: {
                Text(migration.errorMessage ?? "")
            }
        }
    }

    private var pageHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Timeline")
                .font(.bmHeading(34))
                .foregroundStyle(BMColor.textPrimary)
            Spacer(minLength: 8)
            sortMenu
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 16)
    }

    private var sortMenu: some View {
        Menu {
            Picker("Timeline order", selection: $order) {
                ForEach(TimelineOrder.allCases) { value in
                    Text(value.title).tag(value)
                }
            }
        } label: {
            Label(order.title, systemImage: "arrow.up.arrow.down")
                .font(.bmBodyMedium(13))
                .foregroundStyle(BMColor.textPrimary)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(BMColor.cardBackground, in: Capsule())
                .overlay { Capsule().stroke(BMColor.textSecondary.opacity(0.12), lineWidth: 1) }
        }
        .accessibilityLabel("Sort Timeline")
        .accessibilityValue(order.title)
    }

    private var timelineControls: some View {
        VStack(spacing: 12) {
            searchField
            filterBar
        }
        .padding(.top, 4)
        .padding(.bottom, 12)
        .background(BMColor.background)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(BMColor.textSecondary)
            TextField("Search moments, tags, and milestones", text: $search)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
            if !search.isEmpty {
                Button {
                    search = ""
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(BMColor.textSecondary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .font(.bmBody(15))
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous)
                .stroke(searchFocused ? baby.theme.accentColor.opacity(0.65) : BMColor.textSecondary.opacity(0.12), lineWidth: 1)
        }
        .padding(.horizontal, 16)
        .accessibilityLabel("Search Timeline")
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TimelineFilter.allCases) { value in
                    filterButton(value)
                }
            }
            .padding(.horizontal, 16)
        }
        .contentMargins(.horizontal, 0, for: .scrollContent)
    }

    private func filterButton(_ value: TimelineFilter) -> some View {
        let selected = filter == value
        return Button {
            filter = value
            searchFocused = false
        } label: {
            Text(value.title)
                .font(.bmBodyMedium(13))
                .foregroundStyle(selected ? .white : BMColor.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(selected ? baby.theme.accentColor : BMColor.cardBackground, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(value.title)
        .accessibilityValue(selected ? "Selected" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var timelineContent: some View {
        ScrollViewReader { proxy in
            Group {
                if items.isEmpty { emptyState } else { list }
            }
            .onChange(of: searchFocused) { wasFocused, isFocused in
                guard wasFocused, !isFocused else { return }
                proxy.scrollTo("timelineTop", anchor: .top)
            }
        }
    }

    private var list: some View {
        List {
            ForEach(groups, id: \.0) { month, values in
                Section {
                    ForEach(values) { item in
                        NavigationLink {
                            TimelineMomentDetailView(moment: item, baby: baby)
                        } label: {
                            TimelineMomentRow(moment: item, tint: baby.theme.accentColor)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Open \(item.title.isEmpty ? "Timeline item" : item.title)")
                        .listRowBackground(BMColor.background)
                    }
                } header: {
                    Text(month.formatted(.dateTime.month(.wide).year()))
                        .id(month == groups.first?.0 ? "timelineTop" : "timeline-\(month.timeIntervalSinceReferenceDate)")
                }
            }
        }
        .listStyle(.plain)
        .listSectionSpacing(.compact)
        .scrollContentBackground(.hidden)
        .background(BMColor.background)
        .scrollDismissesKeyboard(.interactively)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Your story starts here", systemImage: "sparkles.rectangle.stack")
        } description: {
            Text(search.isEmpty ? "Use Add below to save your baby’s first little moment." : "No moments match your search and filter.")
        }
        .id("timelineTop")
    }


    private func searchable(_ item: TimelineMoment) -> String {
        var values = [item.title, item.text, item.tags.joined(separator: " ")]
        if let id = item.milestoneID,
           let value = MilestoneSeedData.all.first(where: { $0.id == id }) {
            values.append(value.description)
        }
        if let id = item.activityID,
           let value = ActivityCatalog.all.first(where: { $0.id == id }) {
            values.append(value.title)
        }
        return values.joined(separator: " ")
    }
}

private struct TimelineMomentRow: View {
    let moment: TimelineMoment
    let tint: Color

    @State private var image: UIImage?
    @State private var mediaKind: MediaAttachmentKind?

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(moment.title.isEmpty ? label : moment.title)
                        .font(.headline)
                        .lineLimit(2)
                    if moment.isFavorite {
                        Image(systemName: "heart.fill").foregroundStyle(.pink)
                    }
                }
                Text(moment.date, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("\(label) · \(ageText)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .task(id: moment.mediaAttachmentsData) { await loadThumbnail() }
    }

    private var thumbnail: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: emptyIcon).foregroundStyle(tint)
                }
            }
            if mediaKind == .video {
                Label("Video", systemImage: "play.fill")
                    .labelStyle(.iconOnly)
                    .font(.caption)
                    .padding(5)
                    .background(.ultraThinMaterial, in: Circle())
                    .accessibilityLabel("Video attachment")
            }
        }
        .frame(width: 58, height: 58)
        .background(tint.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var emptyIcon: String {
        moment.photoFilename == nil && moment.legacyPhotoData.isEmpty && mediaKind == nil
            ? icon : "photo.badge.exclamationmark"
    }

    private var ageText: String {
        moment.ageMonths == 0 ? "\(moment.ageDays) days old" : "\(moment.ageMonths) months, \(moment.ageDays) days old"
    }

    private var label: String {
        switch moment.kind {
        case .moment: "Moment"
        case .milestone: "Milestone"
        case .activity: "Activity"
        case .diary: "Diary"
        case .checkIn: "Check-in"
        case .guidance: "Saved guidance"
        }
    }

    private var icon: String {
        switch moment.kind {
        case .moment: "photo"
        case .milestone: "flag.fill"
        case .activity: "figure.play"
        case .diary: "book.fill"
        case .checkIn: "heart.text.clipboard"
        case .guidance: "stethoscope"
        }
    }

    private func loadThumbnail() async {
        let first = MediaAttachmentCodec.decode(moment.mediaAttachmentsData).first
        mediaKind = first?.kind
        if let first {
            image = await MediaAttachmentStore.shared.thumbnail(for: first, maxPixels: 180)
        } else {
            image = await MemoryPhotoStore.shared.thumbnail(
                named: moment.photoFilename,
                legacy: moment.legacyPhotoData,
                maxPixels: 180
            )
        }
    }
}
