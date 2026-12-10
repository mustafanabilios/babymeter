import SwiftUI
import StoreKit

/// The Firsts Book, month cards and everyday moments — the part parents will treasure.
struct MemoriesView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store

    enum Pane: Hashable { case firsts, moments }

    @State private var pane: Pane = .firsts
    @State private var editingFirst: FirstKind?
    @State private var newMoment = false
    @State private var editingMoment: ObjectSheet<Moment>?
    @State private var cardMonth: Int?
    @State private var openFirst: OpenFirst?
    @State private var showPoster = false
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
                    FluidSegmented(options: [(value: Pane.firsts, title: tr("Firsts", "الأوائل")),
                                             (value: Pane.moments, title: tr("Moments", "اللحظات"))],
                                   selection: $pane)
                        .padding(.horizontal, Metrics.pad)
                        .readableWidth()

                    switch pane {
                    case .firsts:
                        FirstsReel(baby: baby, metrics: metrics, zoom: zoom,
                                   open: { id in openFirst = OpenFirst(id: id) },
                                   export: { showPoster = true })
                        .transition(.opacity.combined(with: .offset(y: 18)))
                    case .moments:
                        VStack(alignment: .leading, spacing: 26) {
                            monthCards.reveal(0)
                            moments.reveal(1)
                        }
                        .padding(.horizontal, Metrics.pad)
                        .padding(.bottom, 30)
                        .readableWidth()
                        .transition(.opacity.combined(with: .offset(y: 18)))
                    }
                }
            }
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
            .sheet(item: $editingMoment) { item in MomentEditor(baby: baby, existing: item.object) }
            .sheet(item: Binding(get: { cardMonth.map(MonthID.init) }, set: { cardMonth = $0?.month })) { id in
                MonthCardSheet(baby: baby, month: id.month)
            }
            .sheet(isPresented: $showPoster) { PosterSheet(baby: baby) }
            .fullScreenCover(item: $openFirst) { open in
                FirstPageView(baby: baby, itemID: open.id)
                    .navigationTransition(.zoom(sourceID: open.id, in: zoom))
            }
        }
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
                ForEach(baby.momentList, id: \.objectID) { m in
                    Button { editingMoment = ObjectSheet(m) } label: { MomentRow(moment: m, birth: baby.birth) }
                        .buttonStyle(.pressable)
                        .scrollDepth()
                }
            }
        }
    }
}

private struct MonthID: Identifiable {
    let month: Int
    var id: Int { month }
}

// MARK: - Tiles & rows

struct MomentRow: View {
    @ObservedObject var moment: Moment
    let birth: Date

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            if moment.photo != nil {
                BabyPhoto(data: moment.photo, name: "", key: moment.cacheKey, size: 76, cornerRadius: 16)
            } else {
                IconBlob(icon: .word, tint: Palette.sky, size: 76)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(moment.date?.longText ?? "")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Text(BabyAge.text(birthDate: birth, at: moment.date ?? .now))
                    .font(.caption)
                    .foregroundStyle(Palette.clay)
                if let note = moment.note, !note.isEmpty {
                    Text(note).font(.subheadline).foregroundStyle(Palette.ink.opacity(0.85)).lineLimit(3)
                }
                if let by = moment.createdBy, !by.isEmpty {
                    Text(tr("Saved by \(by)", "حفظها \(by)")).font(.caption2).foregroundStyle(Palette.inkFaint)
                }
            }
            Spacer(minLength: 0)
            if moment.isFavorite { Image(systemName: "heart.fill").foregroundStyle(Palette.clay) }
        }
        .card(padding: 14)
    }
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
            if let image = photo.flatMap(UIImage.init(data:)) {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(maxWidth: .infinity).frame(height: 300).clipped()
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
            // Ask for a rating at a happy moment, once, after the third first.
            if state.firstsLogged == 3 { requestReview() }
        }
        dismiss()
    }
}

// MARK: - Moment editor

struct MomentEditor: View {
    @ObservedObject var baby: Baby
    let existing: Moment?

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var photo: Data?
    @State private var date = Date.now
    @State private var note = ""
    @State private var favorite = false
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    let allowed = photo != nil || PhotoAllowance.canAddPhoto(baby: baby, isPremium: store.isPremium)
                    if let image = photo.flatMap(UIImage.init(data:)) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(height: 240).frame(maxWidth: .infinity).clipped()
                            .listRowInsets(EdgeInsets())
                    }
                    if allowed {
                        PhotoPickerButton(data: $photo) {
                            Label(photo == nil ? tr("Add a photo", "أضف صورة") : tr("Change photo", "تغيير الصورة"), systemImage: "camera")
                        }
                    } else {
                        Button { state.paywallReason = .memories } label: {
                            Label(tr("Unlimited photos with Plus", "صور بلا حدود مع بلس"), systemImage: "lock.fill")
                        }
                    }
                }
                Section {
                    DatePicker(tr("Date", "التاريخ"), selection: $date, in: min(baby.birth, .now)...Date.now, displayedComponents: .date)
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
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? tr("New moment", "لحظة جديدة") : tr("Moment", "لحظة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) { save() }
                        .disabled(photo == nil && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                guard !loaded, let existing else { return }
                loaded = true
                photo = existing.photo
                date = existing.date ?? .now
                note = existing.note ?? ""
                favorite = existing.isFavorite
            }
        }
        .paywallHost()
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
        m.photo = photo
        m.date = date
        m.note = note.isEmpty ? nil : note
        m.isFavorite = favorite
        p.save()
        baby.objectWillChange.send()
        WidgetBridge.update(baby: baby, isPremium: store.isPremium)
        dismiss()
    }
}

// MARK: - Month card

enum CardStyle: String, CaseIterable, Identifiable {
    case linen, blush, night
    var id: String { rawValue }

    var background: Color {
        switch self {
        case .linen: Color(light: 0xF7F3EE, dark: 0xF7F3EE)
        case .blush: Color(light: 0xF3DDD3, dark: 0xF3DDD3)
        case .night: Color(light: 0x24201D, dark: 0x24201D)
        }
    }

    var ink: Color {
        self == .night ? Color(light: 0xF3EEE7, dark: 0xF3EEE7) : Color(light: 0x2A2420, dark: 0x2A2420)
    }

    var accent: Color {
        self == .night ? Color(light: 0xE8A487, dark: 0xE8A487) : Color(light: 0xC06B4E, dark: 0xC06B4E)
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
                if let image = photo.flatMap(UIImage.init(data:)) {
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
                    .font(.system(size: 64, weight: .semibold, design: .serif))
                    .foregroundStyle(style.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(month % 12 == 0 ? (month == 12 ? tr("year", "سنة") : tr("years", "سنوات")) : (month == 1 ? tr("month", "شهر") : tr("months", "أشهر")))
                        .font(.system(size: 20, weight: .medium, design: .serif))
                    Text(name)
                        .font(.system(size: 26, weight: .semibold, design: .serif))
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
                    .font(.system(size: 11, weight: .semibold, design: .serif))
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
