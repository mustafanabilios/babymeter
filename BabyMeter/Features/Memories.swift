import CoreData
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import StoreKit

/// The Firsts Book, month cards and everyday moments — the part parents will treasure.
struct MemoriesView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store

    enum Pane: Hashable { case firsts, film, moments }

    @State private var pane: Pane = ScreenshotMode.demoScreen == "film" ? .film : .moments
    // Pull to sync with the family
    @State private var pull = PullTracker()
    @State private var sync: SyncState = .idle
    @ScaledMetric(relativeTo: .largeTitle) private var titleBand: CGFloat = 52
    private static let pullThreshold: CGFloat = 84
    private static let holdHeight: CGFloat = 92

    enum SyncState: Equatable { case idle, syncing, finished(FamilyRefresh.Outcome) }
    @State private var editingFirst: FirstKind?
    @State private var newMoment = false
    @State private var momentSelection: NSManagedObjectID?
    @State private var storyOpen = false
    @State private var albumMoment: ObjectSheet<Moment>?
    @State private var cardMonth: Int?
    @State private var openFirst: OpenFirst?
    @State private var showPoster = false
    @State private var filmStyle: FilmStyle?
    @State private var metrics = ReelMetrics()
    @Namespace private var zoom

    private var saved: [String: FirstMoment] {
        var map: [String: FirstMoment] = [:]
        for f in baby.firstList { if let k = f.kind, map[k] == nil { map[k] = f } }
        return map
    }

    static func kind(for first: FirstMoment) -> FirstKind {
        first.catalogItem ?? FirstKind(id: "custom", title: LText(first.title, first.title), prompt: LText("", ""), symbol: "sparkles", typicalMonths: 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    FluidSegmented(options: [(value: Pane.moments, title: tr("Moments", "اللحظات")),
                                             (value: Pane.film, title: baby.filmTitle),
                                             (value: Pane.firsts, title: tr("Firsts", "الأوائل"))],
                                   selection: $pane)
                        .padding(.horizontal, Metrics.pad)
                        .readableWidth()

                    switch pane {
                    case .firsts:
                        FirstsReel(baby: baby, metrics: metrics, zoom: zoom,
                                   open: { id in openFirst = OpenFirst(id: id) },
                                   export: { showPoster = true })
                        .transition(.opacity)
                    case .film:
                        FilmPane(baby: baby, width: metrics.width, addMoment: { newMoment = true }, open: { filmStyle = $0 })
                            .transition(.opacity)
                    case .moments:
                        VStack(alignment: .leading, spacing: 26) {
                            moments.reveal(0)
                            monthCards.reveal(1)
                        }
                        .padding(.horizontal, Metrics.pad)
                        .padding(.bottom, 30)
                        .readableWidth()
                        .transition(.opacity)
                    }
                }
                .padding(.top, sync == .idle ? 0 : Self.holdHeight)
                .overlay(alignment: .top) { syncHeader }
            }
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                max(0, -(geo.contentOffset.y + geo.contentInsets.top)).rounded()
            } action: { _, new in
                pull.distance = new
                let armed = new >= Self.pullThreshold
                if armed != pull.armed, sync == .idle {
                    pull.armed = armed
                    if armed { Haptics.tap(.soft) }
                }
            }
            .onScrollPhaseChange { old, new in
                if old == .interacting, new != .interacting, pull.armed, sync == .idle {
                    pull.armed = false
                    Task { await syncNow() }
                }
            }
            .accessibilityAction(named: tr("Sync with family", "زامن مع العائلة")) { Task { await syncNow() } }
            .onScrollGeometryChange(for: ReelMetrics.self) { geo in
                ReelMetrics(width: geo.containerSize.width.rounded(),
                            height: geo.containerSize.height.rounded(),
                            bottomInset: geo.contentInsets.bottom.rounded())
            } action: { _, new in
                metrics = new
            }
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.containerSize.height - geo.contentInsets.bottom >= geo.contentSize.height - 2
            } action: { _, atEnd in
                if atEnd, pane == .firsts { Haptics.tap(.soft) }
            }
            .screenBackground()
            .navigationTitle(tr("Memories", "الذكريات"))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { editingFirst = FirstKind(id: "custom", title: LText("A first", "أول مرة"), prompt: LText("", ""), symbol: "sparkles", typicalMonths: 0) } label: {
                            Label(tr("Save a first", "احفظ «أول مرة»"), systemImage: "sparkles")
                        }
                        Button { newMoment = true } label: {
                            Label(tr("Add a moment", "أضف لحظة"), systemImage: "photo.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus").font(.headline)
                    }
                    .accessibilityLabel(tr("Add", "إضافة"))
                }
            }
            .sheet(item: $editingFirst) { kind in FirstEditor(baby: baby, kind: kind, existing: kind.id == "custom" ? nil : saved[kind.id]) }
            .sheet(isPresented: $newMoment) { MomentEditor(baby: baby, existing: nil) }
            .sheet(item: $albumMoment) { item in
                MomentAlbumView(moment: item.object, birth: baby.birth)
                    .navigationTransition(.zoom(sourceID: item.object.objectID, in: zoom))
            }
            .fullScreenCover(isPresented: $storyOpen) {
                MomentStoryScreen(baby: baby, selection: $momentSelection)
                    .navigationTransition(.zoom(sourceID: "moments-stage", in: zoom))
            }
            .onChange(of: baby.momentList.count) { old, new in
                // Show a moment the parent just added.
                guard new > old else { return }
                momentSelection = baby.momentList.max { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }?.objectID
            }
            .sheet(item: Binding(get: { cardMonth.map(MonthID.init) }, set: { cardMonth = $0?.month })) { id in
                MonthCardSheet(baby: baby, month: id.month)
            }
            .sheet(isPresented: $showPoster) { PosterSheet(baby: baby) }
            .onChange(of: state.memoriesPane, initial: true) { _, wanted in
                guard let wanted else { return }
                pane = wanted
                state.memoriesPane = nil
            }
            .fullScreenCover(item: $filmStyle) { style in FilmStudio(baby: baby, startStyle: style) }
            .onChange(of: state.openPoster, initial: true) { _, open in
                guard open else { return }
                state.openPoster = false
                Task {
                    try? await Task.sleep(for: .milliseconds(500))   // let the tab settle first
                    showPoster = true
                }
            }
            .fullScreenCover(item: $openFirst) { open in
                FirstPageView(baby: baby, itemID: open.id)
                    .navigationTransition(.zoom(sourceID: open.id, in: zoom))
            }
        }
    }

    // MARK: Pull to sync

    @ViewBuilder
    private var syncHeader: some View {
        switch sync {
        case .idle:
            PullMark(pull: pull, threshold: Self.pullThreshold, titleBand: titleBand)
        case .syncing, .finished:
            VStack(spacing: 6) {
                SyncMark(phase: markPhase, size: 48)
                Text(syncCaption)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
                    .lineLimit(1)
                    .contentTransition(.opacity)
            }
            .frame(height: Self.holdHeight)
            .padding(.horizontal, Metrics.pad)
            .transition(.opacity.combined(with: .scale(scale: 0.8)))
            .accessibilityElement(children: .combine)
        }
    }

    private var markPhase: SyncMark.Phase {
        switch sync {
        case .idle, .syncing: return .syncing
        case .finished(.failed): return .failed
        case .finished: return .done
        }
    }

    private var syncCaption: String {
        switch sync {
        case .idle, .syncing: return tr("Syncing with your family…", "جارِ المزامنة مع العائلة…")
        case .finished(.synced): return tr("All caught up", "تمت المزامنة")
        case .finished(.nothingNew): return tr("Nothing new from iCloud yet", "لا جديد من iCloud بعد")
        case .finished(.failed(let message)): return message
        }
    }

    @MainActor
    private func syncNow() async {
        guard sync == .idle else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { sync = .syncing }
        let started = Date()
        let outcome = await FamilyRefresh.run()
        // Let the ring fill and empty at least once, so the sync reads as something that happened.
        let shown = Date().timeIntervalSince(started)
        if shown < 1.5 { try? await Task.sleep(for: .seconds(1.5 - shown)) }
        withAnimation(.easeInOut(duration: 0.25)) { sync = .finished(outcome) }
        switch outcome {
        case .synced: Haptics.success()
        case .nothingNew: Haptics.tap(.soft)
        case .failed: Haptics.warning()
        }
        try? await Task.sleep(for: .seconds(outcome == .synced ? 1.1 : 2.2))
        withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) { sync = .idle }
    }

    // MARK: Month cards

    private var monthCards: some View {
        let months = max(1, baby.age.months)
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("Month cards", "بطاقات الأشهر"),
                          subtitle: tr("A keepsake for every month — ready to share", "ذكرى لكل شهر — جاهزة للمشاركة"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach((1...min(months, 36)).reversed(), id: \.self) { m in
                        Button { Haptics.tap(); cardMonth = m } label: {
                            VStack(spacing: 2) {
                                Text("\(m)").font(.serifSize(30)).foregroundStyle(Palette.clay)
                                Text(m == 1 ? tr("month", "شهر") : tr("months", "أشهر"))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Palette.inkSoft)
                            }
                            .frame(width: 84, height: 100)
                            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    // MARK: Moments

    private var moments: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("Moments", "لحظات"),
                          subtitle: tr("Little things you don't want to forget", "تفاصيل صغيرة لا تريد نسيانها"),
                          actionTitle: tr("Add", "أضف")) { newMoment = true }
            if baby.momentList.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled").font(.largeTitle).foregroundStyle(Palette.clay.opacity(0.6))
                    Text(tr("A sleepy face, a funny sound, the first visit to grandma. Save it here.",
                            "وجه نعسان، صوت مضحك، أول زيارة للجدة. احفظها هنا."))
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Palette.inkSoft)
                    Button(tr("Add the first moment", "أضف أول لحظة")) { newMoment = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 6)
                }
                .padding(.vertical, 10)
                .card(padding: 22)
            } else {
                MomentStage(baby: baby, selection: $momentSelection,
                            paused: storyOpen || filmStyle != nil || albumMoment != nil || newMoment || state.selectedTab != .memories,
                            zoom: zoom,
                            openStory: { storyOpen = true },
                            openAlbum: { albumMoment = ObjectSheet($0) })
            }
        }
    }
}

/// How far the page is pulled down. Kept outside the page's own state: it changes on every frame of
/// a pull, and only the little mark that rides the pull should redraw for it.
@MainActor
@Observable
final class PullTracker {
    var distance: CGFloat = 0
    @ObservationIgnored var armed = false
}

/// Rides in the gap the pull opens above the large title, filling as the finger travels.
private struct PullMark: View {
    let pull: PullTracker
    let threshold: CGFloat
    let titleBand: CGFloat

    var body: some View {
        let d = pull.distance
        if d > 6 {
            SyncMark(phase: .pulling(d / threshold), size: 40)
                .scaleEffect(0.7 + 0.3 * min(d / threshold, 1))
                .opacity(Double(min(d / 30, 1)))
                .offset(y: -(titleBand + d / 2) - 25)
                .allowsHitTesting(false)
        }
    }
}

private struct MonthID: Identifiable {
    let month: Int
    var id: Int { month }
}

// MARK: - Photo allowance

/// Free plan: photos on up to 5 memories. Text-only memories are always free.
enum PhotoAllowance {
    static let freeLimit = 5

    static func canAddPhoto(baby: Baby, isPremium: Bool) -> Bool {
        if isPremium { return true }
        let used = baby.firstList.filter { $0.photo != nil }.count + baby.momentList.filter { $0.photo != nil }.count
        return used < freeLimit
    }
}

// MARK: - First editor

struct FirstEditor: View {
    @ObservedObject var baby: Baby
    let kind: FirstKind
    let existing: FirstMoment?

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview

    @State private var photo: Data?
    @State private var date = Date.now
    @State private var note = ""
    @State private var customTitle = ""
    @State private var loaded = false
    @State private var saved = false

    private var isCustom: Bool { kind.id == "custom" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    photoArea
                    if isCustom {
                        TextField(tr("What happened for the first time?", "ماذا حدث لأول مرة؟"), text: $customTitle)
                            .font(.serif(.title2))
                            .padding(16)
                            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
                    } else {
                        HStack(spacing: 12) {
                            IconBlob(icon: kind.icon, tint: Palette.clay, size: 48)
                            Text(kind.title.text).font(.serif(.title)).foregroundStyle(Palette.ink)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        DatePicker(tr("When", "متى"), selection: $date, in: min(baby.birth, .now)...Date.now, displayedComponents: .date)
                            .font(.headline)
                        Text(tr("\(baby.displayName) was \(BabyAge.text(birthDate: baby.birth, at: date))", "كان عمر \(baby.displayName) \(BabyAge.text(birthDate: baby.birth, at: date))"))
                            .font(.subheadline)
                            .foregroundStyle(Palette.clay)
                    }
                    .card()
                    TextField(tr("How did it feel? Who was there?", "كيف كان الشعور؟ من كان حاضرًا؟"), text: $note, axis: .vertical)
                        .lineLimit(4...10)
                        .padding(16)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
                    if let existing {
                        Button(role: .destructive) {
                            Persistence.shared.delete(existing)
                            dismiss()
                        } label: {
                            Text(tr("Delete this first", "حذف هذه الذكرى")).frame(maxWidth: .infinity)
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) { save() }
                        .fontWeight(.semibold)
                        .disabled(isCustom && customTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
            .sensoryFeedback(.success, trigger: saved)
        }
        .paywallHost()
    }

    @ViewBuilder
    private var photoArea: some View {
        let allowed = photo != nil || PhotoAllowance.canAddPhoto(baby: baby, isPremium: store.isPremium)
        ZStack {
            if let photo {
                Color.clear
                    .frame(maxWidth: .infinity).frame(height: 300)
                    .overlay { StoredPhoto(data: photo, key: "first-editor", maxSide: 900) { Palette.sunken } }
                    .clipped()
            } else {
                Palette.claySoft.opacity(0.6).frame(height: 220)
                VStack(spacing: 8) {
                    Image(systemName: allowed ? "camera" : "lock.fill").font(.title)
                    Text(allowed ? tr("Add a photo", "أضف صورة") : tr("Unlimited photos with Plus", "صور بلا حدود مع بلس"))
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(Palette.clay)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
        .overlay {
            if allowed {
                PhotoPickerButton(data: $photo) { Color.clear.contentShape(Rectangle()) }
            } else {
                Button { state.paywallReason = .memories } label: { Color.clear.contentShape(Rectangle()) }
            }
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let existing {
            photo = existing.photo
            date = existing.date ?? .now
            note = existing.note ?? ""
            customTitle = existing.customTitle ?? ""
        }
    }

    private func save() {
        let p = Persistence.shared
        let first = existing ?? p.make(FirstMoment.self, for: baby)
        if existing == nil {
            first.uuid = UUID()
            first.createdAt = .now
            first.createdBy = state.displayAuthor
            first.baby = baby
            first.kind = isCustom ? "custom-\(UUID().uuidString.prefix(8))" : kind.id
        }
        first.customTitle = isCustom ? customTitle.trimmingCharacters(in: .whitespaces) : nil
        first.date = date
        first.note = note.isEmpty ? nil : note
        first.photo = photo
        p.save()
        baby.objectWillChange.send()
        WidgetBridge.update(baby: baby, isPremium: store.isPremium)
        saved.toggle()
        if existing == nil {
            let title = isCustom ? customTitle.trimmingCharacters(in: .whitespaces) : kind.title.text
            Celebrations.shared.celebrate(
                tr("\(baby.displayName): \(title)!", "\(baby.displayName): \(title)!"),
                subtitle: tr("Saved forever in the Firsts Book, at \(BabyAge.text(birthDate: baby.birth, at: date)).",
                             "حُفظت للأبد في كتاب الأوائل، بعمر \(BabyAge.text(birthDate: baby.birth, at: date))."),
                icon: isCustom ? .sparkle : kind.icon, delay: 0.45)
            state.firstsLogged += 1
            if state.firstsLogged == 3 && !store.isPremium && !UserDefaults.standard.bool(forKey: "upsell.afterThirdFirst") {
                // The parent has felt the value: offer Plus once, gently, after the celebration.
                UserDefaults.standard.set(true, forKey: "upsell.afterThirdFirst")
                let appState = state
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) { appState.paywallReason = .memories }
            } else if state.firstsLogged == 3 {
                // Ask for a rating at a happy moment, once, after the third first.
                requestReview()
            }
        }
        dismiss()
    }
}

// MARK: - Moment editor

/// A photo or video waiting to be saved with a moment.
struct MediaDraft: Identifiable {
    let id = UUID()
    let kind: MomentMediaKind
    /// New media carries its data; media already saved keeps it in Core Data.
    let data: Data?
    /// The photo, or a video's poster frame — what the thumbnail shows.
    let still: Data?
    let duration: Double
    let existing: MomentMedia?
}

struct MomentEditor: View {
    @ObservedObject var baby: Baby
    let existing: Moment?

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var drafts: [MediaDraft] = []
    @State private var picks: [PhotosPickerItem] = []
    @State private var importing = 0
    @State private var date = Date.now
    @State private var note = ""
    @State private var favorite = false
    @State private var loaded = false
    @State private var dateChosen = false

    /// Plus: up to 10 photos and videos in one moment. Free: one photo.
    static let plusLimit = 10
    private var limit: Int { store.isPremium ? Self.plusLimit : 1 }
    private var allowed: Bool {
        !drafts.isEmpty || existing?.photo != nil || PhotoAllowance.canAddPhoto(baby: baby, isPremium: store.isPremium)
    }
    private var room: Int { max(0, limit - drafts.count - importing) }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        mediaStrip
                        if allowed && room > 0 {
                            PhotosPicker(selection: $picks, maxSelectionCount: room, selectionBehavior: .ordered,
                                         matching: store.isPremium ? .any(of: [.images, .videos]) : .images,
                                         photoLibrary: .shared()) {
                                Label(addTitle, systemImage: store.isPremium ? "photo.badge.plus" : "camera")
                            }
                        }
                        if !store.isPremium && (!drafts.isEmpty || !allowed) {
                            Button { state.paywallReason = .memories } label: {
                                Label(tr("More photos and videos with Plus", "صور وفيديوهات أكثر مع بلس"), systemImage: "lock.fill")
                            }
                        }
                    } footer: {
                        if store.isPremium {
                            Text(tr("Up to 10 photos or videos. The first one is the cover; a video keeps its first minute.",
                                    "حتى 10 صور أو فيديوهات. الأولى هي الغلاف، ويُحفظ أول دقيقة من الفيديو."))
                        }
                    }
                    Section {
                        DatePicker(tr("Date", "التاريخ"), selection: Binding(get: { date }, set: { date = $0; dateChosen = true }), in: min(baby.birth, .now)...Date.now, displayedComponents: .date)
                        TextField(tr("What happened?", "ماذا حدث؟"), text: $note, axis: .vertical)
                            .lineLimit(3...10)
                        Toggle(tr("Favourite", "مفضّلة"), isOn: $favorite)
                    } footer: {
                        Text(tr("\(baby.displayName) was \(BabyAge.text(birthDate: baby.birth, at: date))", "كان عمر \(baby.displayName) \(BabyAge.text(birthDate: baby.birth, at: date))"))
                    }
                    if let existing {
                        Section {
                            Button(tr("Delete moment", "حذف اللحظة"), role: .destructive) {
                                Persistence.shared.delete(existing)
                                baby.objectWillChange.send()
                                dismiss()
                            }
                        }
                    }
                }
                .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .navigationTitle(existing == nil ? tr("New moment", "لحظة جديدة") : tr("Moment", "لحظة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) { save() }
                        .disabled(importing > 0 || (drafts.isEmpty && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                }
            }
            .onChange(of: picks) { _, items in importPicks(items) }
            .onAppear(perform: load)
        }
        .paywallHost()
    }

    private var addTitle: String {
        if store.isPremium {
            return drafts.isEmpty ? tr("Add photos or videos", "أضف صورًا أو فيديوهات") : tr("Add more", "أضف المزيد")
        }
        return tr("Add a photo", "أضف صورة")
    }

    @ViewBuilder
    private var mediaStrip: some View {
        if !drafts.isEmpty || importing > 0 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(drafts) { draft in
                        DraftThumb(draft: draft, isCover: draft.id == drafts.first?.id) {
                            withAnimation(Motion.snappy) { drafts.removeAll { $0.id == draft.id } }
                        } makeCover: {
                            guard let i = drafts.firstIndex(where: { $0.id == draft.id }) else { return }
                            withAnimation(Motion.snappy) { drafts.insert(drafts.remove(at: i), at: 0) }
                        }
                    }
                    ForEach(0..<importing, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Palette.sunken)
                            .frame(width: 96, height: 128)
                            .overlay {
                                VStack(spacing: 6) {
                                    ProgressView()
                                    Text(tr("Preparing", "جارٍ التجهيز")).font(.caption2).foregroundStyle(Palette.inkSoft)
                                }
                            }
                    }
                }
                .padding(.vertical, 4)
            }
            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
        }
    }

    private func load() {
        guard !loaded, let existing else { return }
        loaded = true
        date = existing.date ?? .now
        note = existing.note ?? ""
        favorite = existing.isFavorite
        let list = existing.mediaList
        if list.isEmpty {
            if let photo = existing.photo {
                drafts = [MediaDraft(kind: .photo, data: photo, still: photo, duration: 0, existing: nil)]
            }
        } else {
            drafts = list.map { m in
                let kind = MomentMediaKind(rawValue: m.kind ?? "") ?? .photo
                return MediaDraft(kind: kind, data: nil, still: kind == .video ? m.poster : m.data, duration: m.duration, existing: m)
            }
        }
    }

    private func importPicks(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        picks = []
        importing += items.count
        Task { @MainActor in
            for item in items {
                if let (draft, taken) = await Self.draft(from: item) {
                    // A new moment starts on the day its first photo was taken, until the parent picks another.
                    if existing == nil, !dateChosen, let taken {
                        let day = min(max(taken, min(baby.birth, .now)), .now)
                        date = drafts.isEmpty ? day : min(date, day)
                    }
                    withAnimation(Motion.snappy) {
                        if draft.kind == .video {
                            // A video leads the moment: it's what plays first.
                            let firstPhoto = drafts.firstIndex { $0.kind == .photo } ?? drafts.count
                            drafts.insert(draft, at: firstPhoto)
                        } else {
                            drafts.append(draft)
                        }
                    }
                }
                importing -= 1
            }
        }
    }

    private static func draft(from item: PhotosPickerItem) async -> (MediaDraft, Date?)? {
        if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
            guard let movie = try? await item.loadTransferable(type: PickedMovie.self) else { return nil }
            let taken = await MediaDate.video(at: movie.url)
            guard let prepared = try? await VideoTools.prepare(url: movie.url) else { return nil }
            return (MediaDraft(kind: .video, data: prepared.data, still: prepared.poster, duration: prepared.duration, existing: nil), taken)
        }
        guard let raw = try? await item.loadTransferable(type: Data.self),
              let photo = ImageTools.compressed(raw) else { return nil }
        return (MediaDraft(kind: .photo, data: photo, still: photo, duration: 0, existing: nil), MediaDate.photo(raw))
    }

    private func save() {
        let p = Persistence.shared
        let m = existing ?? p.make(Moment.self, for: baby)
        if existing == nil {
            m.uuid = UUID()
            m.createdAt = .now
            m.createdBy = state.displayAuthor
            m.baby = baby
        }

        // Media: drop what was removed, add what's new, keep the chosen order.
        let kept = Set(drafts.compactMap { $0.existing?.objectID })
        for old in m.mediaList where !kept.contains(old.objectID) { p.viewContext.delete(old) }
        let singleNewPhoto = drafts.count == 1 && drafts[0].kind == .photo && drafts[0].existing == nil
        if !singleNewPhoto {
            for (i, draft) in drafts.enumerated() {
                let media: MomentMedia
                if let saved = draft.existing {
                    media = saved
                } else {
                    media = p.make(MomentMedia.self, for: baby)
                    media.uuid = UUID()
                    media.createdAt = .now
                    media.kind = draft.kind.rawValue
                    media.data = draft.data
                    media.poster = draft.kind == .video ? draft.still : nil
                    media.duration = draft.duration
                    media.moment = m
                }
                media.order = Int16(i)
            }
        }
        // The cover: the moment's own photo, used by thumbnails, widgets and posters.
        if let still = drafts.first?.still {
            m.photo = singleNewPhoto ? still : (ImageTools.compressed(still, maxSide: 1000, quality: 0.55) ?? still)
        } else {
            m.photo = nil
        }

        m.date = date
        m.note = note.isEmpty ? nil : note
        m.isFavorite = favorite
        p.save()
        baby.objectWillChange.send()
        WidgetBridge.update(baby: baby, isPremium: store.isPremium)
        dismiss()
    }
}

private struct DraftThumb: View {
    let draft: MediaDraft
    let isCover: Bool
    let remove: () -> Void
    let makeCover: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 96, height: 128)
            .overlay {
                StoredPhoto(data: draft.still, key: draft.id.uuidString, maxSide: 240) { Palette.sunken }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 4) {
                    if draft.kind == .video {
                        Image(systemName: "play.fill")
                        Text(String(format: "%d:%02d", Int(draft.duration) / 60, Int(draft.duration) % 60))
                    }
                    if isCover { Text(tr("Cover", "الغلاف")) }
                }
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.45), radius: 3)
                .padding(7)
            }
            .overlay(alignment: .topTrailing) {
                Button(action: remove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.45))
                }
                .buttonStyle(.plain)
                .padding(4)
                .accessibilityLabel(tr("Remove", "إزالة"))
            }
            .contextMenu {
                if !isCover {
                    Button(action: makeCover) { Label(tr("Make cover", "اجعلها الغلاف"), systemImage: "star") }
                }
                Button(role: .destructive, action: remove) { Label(tr("Remove", "إزالة"), systemImage: "trash") }
            }
    }
}

// MARK: - Month card

enum CardStyle: String, CaseIterable, Identifiable {
    case linen, blush, night
    var id: String { rawValue }

    var background: Color {
        switch self {
        case .linen: Color(light: 0xFBF6EE, dark: 0xFBF6EE)
        case .blush: Color(light: 0xF9DCCB, dark: 0xF9DCCB)
        case .night: Color(light: 0x151C36, dark: 0x151C36)
        }
    }

    var ink: Color {
        self == .night ? Color(light: 0xF4EEE6, dark: 0xF4EEE6) : Color(light: 0x22304F, dark: 0x22304F)
    }

    var accent: Color {
        self == .night ? Color(light: 0xFFC98A, dark: 0xFFC98A) : Color(light: 0xB95536, dark: 0xB95536)
    }

    var title: String {
        switch self {
        case .linen: tr("Linen", "كتّان")
        case .blush: tr("Blush", "وردي")
        case .night: tr("Night", "ليلي")
        }
    }
}

struct MonthCardView: View {
    let name: String
    let month: Int
    let date: Date
    let photo: Data?
    let firsts: [String]
    let measurement: String?
    let style: CardStyle
    let watermark: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                if let image = ImageTools.thumbnail(for: photo, key: "month-card", maxSide: 960) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    style.accent.opacity(0.15)
                    Image(systemName: "heart.fill").font(.system(size: 60)).foregroundStyle(style.accent.opacity(0.5))
                }
            }
            .frame(width: 312, height: 250)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            HStack(alignment: .lastTextBaseline, spacing: 10) {
                Text(month % 12 == 0 ? "\(month / 12)" : "\(month)")
                    .font(.serifSize(64, weight: .bold))
                    .foregroundStyle(style.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(month % 12 == 0 ? (month == 12 ? tr("year", "سنة") : tr("years", "سنوات")) : (month == 1 ? tr("month", "شهر") : tr("months", "أشهر")))
                        .font(.serifSize(20, weight: .medium))
                    Text(name)
                        .font(.serifSize(26, weight: .semibold))
                }
                .foregroundStyle(style.ink)
                Spacer(minLength: 0)
            }
            Text(date.longText)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(style.ink.opacity(0.7))
            if !firsts.isEmpty {
                Text(tr("This month: ", "هذا الشهر: ") + firsts.joined(separator: " · "))
                    .font(.system(size: 13))
                    .foregroundStyle(style.ink.opacity(0.85))
                    .lineLimit(2)
            }
            if let measurement {
                Text(measurement).font(.system(size: 13)).foregroundStyle(style.ink.opacity(0.7))
            }
            Spacer(minLength: 0)
            if watermark {
                Text("BabyMeter")
                    .font(.serifSize(11, weight: .semibold))
                    .foregroundStyle(style.ink.opacity(0.45))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(24)
        .frame(width: 360, height: 450)
        .background(style.background)
    }
}

struct MonthCardSheet: View {
    @ObservedObject var baby: Baby
    let month: Int

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var style: CardStyle = .linen
    @State private var customPhoto: Data?
    @State private var rendered: UIImage?
    @State private var savedToPhotos = false

    private var cardDate: Date {
        Calendar.current.date(byAdding: .month, value: month, to: Calendar.current.startOfDay(for: baby.birth)) ?? .now
    }

    private var monthRange: ClosedRange<Date> {
        let start = Calendar.current.date(byAdding: .month, value: month - 1, to: baby.birth) ?? baby.birth
        return start...max(start, cardDate.addingTimeInterval(86_399))
    }

    private var defaultPhoto: Data? {
        let range = monthRange
        let inMonth = baby.allPhotos.first { range.contains($0.date) }?.data
        return inMonth ?? baby.photo
    }

    private var firsts: [String] {
        let range = monthRange
        return baby.firstList.filter { range.contains($0.date ?? .distantPast) }.prefix(3).map(\.title)
    }

    private var measurement: String? {
        let range = monthRange
        guard let g = baby.growthList.last(where: { range.contains($0.date ?? .distantPast) }) else { return nil }
        var parts: [String] = []
        if g.weightKg > 0 { parts.append(state.units.weight(g.weightKg)) }
        if g.lengthCm > 0 { parts.append(state.units.length(g.lengthCm)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var card: some View {
        MonthCardView(name: baby.displayName, month: month, date: cardDate, photo: customPhoto ?? defaultPhoto,
                      firsts: firsts, measurement: measurement, style: style, watermark: !store.isPremium)
            .environment(\.layoutDirection, state.layoutDirection)
            .environment(\.locale, L10n.locale)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    card
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 24, y: 12)
                        .padding(.top, 10)

                    HStack(spacing: 8) {
                        ForEach(CardStyle.allCases) { s in
                            Button {
                                if s == .linen || store.isPremium { style = s } else { state.paywallReason = .cards }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(s.title)
                                    if s != .linen && !store.isPremium { Image(systemName: "lock.fill").font(.caption2) }
                                }
                            }
                            .buttonStyle(ChipStyle(selected: style == s))
                        }
                    }

                    PhotoPickerButton(data: $customPhoto) {
                        Label(tr("Choose a different photo", "اختر صورة أخرى"), systemImage: "photo")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.clay)
                    }

                    if let rendered {
                        let image = Image(uiImage: rendered)
                        ShareLink(item: image, preview: SharePreview(tr("\(baby.displayName) · month \(month)", "\(baby.displayName) · الشهر \(month)"), image: image)) {
                            Label(tr("Share", "مشاركة"), systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        Button {
                            UIImageWriteToSavedPhotosAlbum(rendered, nil, nil, nil)
                            savedToPhotos = true
                        } label: {
                            Label(savedToPhotos ? tr("Saved to Photos", "حُفظت في الصور") : tr("Save to Photos", "احفظ في الصور"),
                                  systemImage: savedToPhotos ? "checkmark" : "arrow.down.to.line")
                        }
                        .buttonStyle(SoftButtonStyle())
                        .disabled(savedToPhotos)
                    }
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(tr("Month \(month)", "الشهر \(month)"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Close", "إغلاق")) { dismiss() } }
            }
            .task(id: "\(style.rawValue)-\(customPhoto?.count ?? 0)") { render() }
            .sensoryFeedback(.success, trigger: savedToPhotos)
        }
        .paywallHost()
    }

    @MainActor
    private func render() {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        rendered = renderer.uiImage
        savedToPhotos = false
    }
}
