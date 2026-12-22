import SwiftUI

// The Firsts Book as a reel: one big card per first, photo edge to edge, bold title.
// Tapping a card zooms it to fill the screen. Scrolling past the last card zooms the whole
// book out into a wall of cards and reveals the baby's name, e.g. "OSAMA'S FIRSTS".

// MARK: - Data

/// One page of the reel: a saved first, or a page still waiting to be filled.
struct ReelItem: Identifiable {
    let id: String
    let kind: FirstKind
    let first: FirstMoment?
    let tint: Int

    var isSaved: Bool { first != nil }
    var title: String { first?.title ?? kind.title.text }
    var icon: BMIcon { first?.icon ?? kind.icon }

    var hasPhoto: Bool { first?.photo != nil }

    /// Decoded right away, for the poster renderer. Cards on screen use `StoredPhoto`.
    func photo(maxSide: CGFloat) -> UIImage? {
        guard let first else { return nil }
        return ImageTools.thumbnail(for: first.photo, key: first.cacheKey, maxSide: maxSide)
    }

    /// The small line above the title: when it happened, or when it usually comes.
    func caption(birth: Date, ageMonths: Double) -> String {
        if let first {
            guard let date = first.date else { return tr("Saved", "محفوظة") }
            return tr("At \(BabyAge.text(birthDate: birth, at: date))", "بعمر \(BabyAge.text(birthDate: birth, at: date))")
        }
        if kind.id == "eid" { return tr("Whenever it comes", "متى ما جاء") }
        if kind.typicalMonths > ageMonths { return Self.usually(kind.typicalMonths) }
        return tr("Waiting for this page", "صفحة بانتظارك")
    }

    private static func usually(_ months: Double) -> String {
        if months < 0.25 { return tr("In the first days", "في الأيام الأولى") }
        if months < 2, months != 1 {
            let weeks = Int(months * 30.4375 / 7)
            return tr("Usually around \(Count.weeks(weeks))", "المعتاد: \(Count.weeks(weeks))")
        }
        let whole = Int(months)
        if months - Double(whole) >= 0.5 {
            return tr("Usually around \(whole)–\(whole + 1) months", "المعتاد: \(whole)–\(whole + 1) أشهر")
        }
        return tr("Usually around \(Count.months(whole))", "المعتاد: \(Count.months(whole))")
    }
}

enum FirstsReelData {
    /// Saved firsts in the order they happened, then the pages still waiting, in the order
    /// babies usually reach them — the story so far, then what's coming.
    static func items(for baby: Baby) -> [ReelItem] {
        var byKind: [String: FirstMoment] = [:]
        var custom: [FirstMoment] = []
        for first in baby.firstList {
            if first.catalogItem != nil {
                if let k = first.kind, byKind[k] == nil { byKind[k] = first }
            } else {
                custom.append(first)
            }
        }
        var saved: [ReelItem] = []
        for (index, kind) in FirstsCatalog.all.enumerated() {
            if let first = byKind[kind.id] { saved.append(ReelItem(id: kind.id, kind: kind, first: first, tint: index)) }
        }
        for (index, first) in custom.enumerated() {
            saved.append(ReelItem(id: "custom-" + (first.uuid?.uuidString ?? first.cacheKey),
                                  kind: MemoriesView.kind(for: first), first: first, tint: index + 1))
        }
        saved.sort { ($0.first?.date ?? .distantPast) < ($1.first?.date ?? .distantPast) }
        let waiting = FirstsCatalog.all.enumerated()
            .filter { byKind[$0.element.id] == nil }
            .map { ReelItem(id: $0.element.id, kind: $0.element, first: nil, tint: $0.offset) }
        return saved + waiting
    }

    static func item(id: String, baby: Baby) -> ReelItem? {
        items(for: baby).first { $0.id == id }
    }
}

/// Soft background and strong accent for pages without a photo.
enum ReelTint {
    private static let pairs: [(soft: Color, strong: Color)] = [
        (Palette.claySoft, Palette.clay), (Palette.sageSoft, Palette.sage),
        (Palette.skySoft, Palette.sky), (Palette.butterSoft, Palette.butter),
    ]
    static func soft(_ i: Int) -> Color { pairs[abs(i) % pairs.count].soft }
    static func strong(_ i: Int) -> Color { pairs[abs(i) % pairs.count].strong }
}

/// Size of the scroll view the reel lives in, read once per layout change.
struct ReelMetrics: Equatable {
    var width: CGFloat = 393
    var height: CGFloat = 760
    var bottomInset: CGFloat = 112

    var cardWidth: CGFloat { min((width * 0.78).rounded(), 380) }
    var cardHeight: CGFloat { (cardWidth * 1.04).rounded() }
    var gap: CGFloat { (cardWidth * 0.11).rounded() }
    var finaleHeight: CGFloat { max(320, (height * 0.6).rounded()) }
    /// Side columns sit just past the screen edges until the book zooms out.
    var sideOffset: CGFloat { max(cardWidth + gap, cardWidth + width * 0.22) }
}

func reelClamp(_ x: CGFloat) -> CGFloat { min(max(x, 0), 1) }

// MARK: - The reel

struct FirstsReel: View {
    @ObservedObject var baby: Baby
    let metrics: ReelMetrics
    let zoom: Namespace.ID
    let open: (String) -> Void
    let export: () -> Void

    var body: some View {
        let items = FirstsReelData.items(for: baby)
        let ageMonths = baby.age.developmentalMonths
        let m = metrics
        let filled = Set(items.compactMap { $0.first == nil ? nil : $0.kind.id }).intersection(FirstsCatalog.all.map(\.id)).count

        VStack(spacing: 0) {
            VStack(spacing: m.gap) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Button {
                        Haptics.tap()
                        open(item.id)
                    } label: {
                        ReelCard(item: item, birth: baby.birth, ageMonths: ageMonths, width: m.cardWidth)
                    }
                    .buttonStyle(.pressable)
                    .matchedTransitionSource(id: item.id, in: zoom) { source in
                        source.clipShape(RoundedRectangle(cornerRadius: ReelCard.radius, style: .continuous))
                    }
                    .reveal(min(index, 3))
                    .accessibilityLabel("\(item.title), \(item.caption(birth: baby.birth, ageMonths: ageMonths))")
                }
            }
            .frame(maxWidth: .infinity)
            .background(alignment: .bottom) {
                sideColumns(items: items, ageMonths: ageMonths)
            }
            .visualEffect { effect, proxy in
                // 0 while the last card is still scrolling in, 1 once the finale fills the screen.
                let frame = proxy.frame(in: .scrollView)
                let viewport = proxy.bounds(of: .scrollView)?.height ?? m.height
                let p = reelClamp((viewport - m.bottomInset - frame.maxY) / m.finaleHeight)
                let eased = p * p * (3 - 2 * p)
                return effect.scaleEffect(1 - 0.5 * eased, anchor: .bottom)
            }

            ReelFinale(name: baby.displayName, filled: filled, total: FirstsCatalog.all.count,
                       height: m.finaleHeight, bottomInset: m.bottomInset, onExport: export)
        }
    }

    /// The other pages of the book, waiting just off screen on both sides. They slide into
    /// view as the book zooms out, so the end reads as a whole wall of memories.
    private func sideColumns(items: [ReelItem], ageMonths: Double) -> some View {
        let m = metrics
        let pool = Array(items.dropLast())
            .sorted { ($0.first?.photo != nil ? 0 : 1) < ($1.first?.photo != nil ? 0 : 1) }
        let source = pool.isEmpty ? items : pool
        return ZStack(alignment: .bottom) {
            column(Self.pick(source, from: 0), ageMonths: ageMonths)
                .offset(x: -m.sideOffset, y: m.cardHeight * 0.16)
            column(Self.pick(source, from: 1), ageMonths: ageMonths)
                .offset(x: m.sideOffset, y: -m.cardHeight * 0.3)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func pick(_ source: [ReelItem], from offset: Int) -> [ReelItem] {
        guard !source.isEmpty else { return [] }
        return (0..<3).map { source[(offset + $0 * 2) % source.count] }
    }

    private func column(_ cards: [ReelItem], ageMonths: Double) -> some View {
        VStack(spacing: metrics.gap) {
            ForEach(Array(cards.enumerated()), id: \.offset) { _, item in
                ReelCard(item: item, birth: baby.birth, ageMonths: ageMonths, width: metrics.cardWidth)
            }
        }
    }
}

// MARK: - Card

struct ReelCard: View {
    static let radius: CGFloat = 28

    let item: ReelItem
    let birth: Date
    let ageMonths: Double
    let width: CGFloat

    @State private var draw = 0

    private var height: CGFloat { (width * 1.04).rounded() }

    var body: some View {
        let onPhoto = item.hasPhoto
        ZStack(alignment: .bottom) {
            ReelBackdrop(item: item, maxSide: 700, iconSize: width * 0.36,
                         iconLift: height * 0.1, drawTrigger: draw)
            ReelTitle(caption: item.caption(birth: birth, ageMonths: ageMonths), title: item.title,
                      onPhoto: onPhoto, accent: ReelTint.strong(item.tint),
                      titleSize: 31, captionSize: 10.5, lines: 1, stacked: false)
                .padding(.horizontal, 16)
                .padding(.bottom, 18)
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .onScrollVisibilityChange(threshold: 0.35) { visible in
            if visible, !onPhoto { draw += 1 }
        }
    }
}

/// Photo edge to edge with a soft dark fade, or a tinted page with the first's own icon.
struct ReelBackdrop: View {
    let item: ReelItem
    /// How large the photo is decoded.
    var maxSide: CGFloat = 700
    /// Already decoded, for renderers that can't wait (the poster).
    var rendered: UIImage? = nil
    let iconSize: CGFloat
    let iconLift: CGFloat
    var drawTrigger: Int = 0

    var body: some View {
        if let first = item.first, let photo = first.photo {
            Color.clear
                .overlay {
                    if let rendered {
                        Image(uiImage: rendered).resizable().scaledToFill()
                    } else {
                        StoredPhoto(data: photo, key: first.cacheKey, maxSide: maxSide) { ReelTint.strong(item.tint).opacity(0.5) }
                    }
                }
                .clipped()
                .overlay {
                    LinearGradient(stops: [.init(color: .black.opacity(0), location: 0.4),
                                           .init(color: .black.opacity(0.72), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
        } else {
            ZStack {
                ReelTint.soft(item.tint)
                BMIconView(icon: item.icon, size: iconSize,
                           color: ReelTint.strong(item.tint).opacity(item.isSaved ? 1 : 0.75),
                           weight: 1.25, drawTrigger: drawTrigger)
                    .offset(y: -iconLift)
            }
        }
    }
}

/// Small spaced caption over a heavy, condensed title — the reel's voice.
struct ReelTitle: View {
    let caption: String
    let title: String
    let onPhoto: Bool
    let accent: Color
    let titleSize: CGFloat
    let captionSize: CGFloat
    let lines: Int
    /// Puts a two-word title on two lines, poster style.
    let stacked: Bool

    var body: some View {
        VStack(spacing: titleSize * 0.1) {
            Text(L10n.isArabic ? caption : caption.uppercased())
                .font(.system(size: captionSize, weight: .semibold))
                .tracking(L10n.isArabic ? 0 : captionSize * 0.12)
                .foregroundStyle(onPhoto ? Color.white.opacity(0.85) : accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(displayTitle)
                .font(.system(size: titleSize, weight: .heavy).width(.compressed))
                .foregroundStyle(onPhoto ? Color.white : Palette.ink)
                .lineLimit(lines)
                .minimumScaleFactor(0.5)
        }
        .multilineTextAlignment(.center)
    }

    private var displayTitle: String {
        guard stacked else { return title }
        let words = title.split(separator: " ")
        return words.count == 2 ? words.joined(separator: "\n") : title
    }
}

// MARK: - Finale

/// The end of the book: the baby's name, big and wide, rising in as the wall zooms out.
struct ReelFinale: View {
    let name: String
    let filled: Int
    let total: Int
    let height: CGFloat
    let bottomInset: CGFloat
    let onExport: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(L10n.isArabic ? "أوائل \(name)" : "\(name)'s Firsts".uppercased())
                .font(.system(size: 40, weight: .black).width(.expanded))
                .tracking(L10n.isArabic ? 0 : 2.5)
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.45)
            Text(tr("\(filled) of \(total) pages filled — every first, kept forever.",
                    "\(filled) من \(total) صفحة — كل أول مرة محفوظة للأبد."))
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
                .frame(maxWidth: 270)
            Button {
                Haptics.tap()
                onExport()
            } label: {
                Label(tr("Export as poster", "صدّرها كبوستر"), systemImage: "photo.artframe")
                    .font(.headline)
                    .foregroundStyle(Palette.onAccent)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 13)
                    .background(Palette.clay, in: Capsule())
                    .shadow(color: Palette.clay.opacity(0.3), radius: 12, y: 6)
            }
            .buttonStyle(.pressable)
            .padding(.top, 14)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 28)
        .offset(y: -height * 0.06)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .visualEffect { effect, proxy in
            let frame = proxy.frame(in: .scrollView)
            let viewport = proxy.bounds(of: .scrollView)?.height ?? 800
            let p = reelClamp((viewport - bottomInset - frame.minY) / max(frame.height, 1))
            let t = reelClamp((p - 0.5) / 0.5)
            return effect
                .opacity(t)
                .offset(y: (1 - t) * 44)
                .scaleEffect(0.94 + 0.06 * t)
        }
    }
}

// MARK: - Full-screen page

struct OpenFirst: Identifiable {
    let id: String
}

/// A first, filling the whole screen. Reached by zooming out of its card.
struct FirstPageView: View {
    @ObservedObject var baby: Baby
    let itemID: String

    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var draw = 0

    var body: some View {
        let item = FirstsReelData.item(id: itemID, baby: baby)
        ZStack {
            if let item {
                page(item)
            }
        }
        .statusBarHidden()
        .overlay(alignment: .top) { CelebrationOverlay() }
        .sheet(isPresented: $editing) {
            if let item = FirstsReelData.item(id: itemID, baby: baby) {
                FirstEditor(baby: baby, kind: item.first.map(MemoriesView.kind(for:)) ?? item.kind, existing: item.first)
            }
        }
        .onChange(of: item == nil) { _, gone in if gone { dismiss() } }
        .onAppear { draw += 1 }
    }

    private func page(_ item: ReelItem) -> some View {
        let onPhoto = item.hasPhoto
        let ageMonths = baby.age.developmentalMonths
        return ZStack(alignment: .bottom) {
            Color.clear
            VStack(spacing: 16) {
                ReelTitle(caption: item.caption(birth: baby.birth, ageMonths: ageMonths), title: item.title,
                          onPhoto: onPhoto, accent: ReelTint.strong(item.tint),
                          titleSize: 68, captionSize: 13, lines: 3, stacked: true)
                    .reveal(0)
                details(item, onPhoto: onPhoto)
                    .reveal(1)
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 26)
            .frame(maxWidth: 560)
        }
        .background {
            GeometryReader { geo in
                ReelBackdrop(item: item, maxSide: 1400, iconSize: min(geo.size.width * 0.46, 260),
                             iconLift: geo.size.height * 0.14, drawTrigger: draw)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .overlay(alignment: .top) {
                        if onPhoto {
                            LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: 160)
                        }
                    }
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .top) { topBar(item, onPhoto: onPhoto) }
    }

    @ViewBuilder
    private func details(_ item: ReelItem, onPhoto: Bool) -> some View {
        let text = onPhoto ? Color.white : Palette.ink
        if let first = item.first {
            VStack(spacing: 8) {
                if let date = first.date {
                    Text(date.longText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(text.opacity(0.8))
                }
                if let note = first.note, !note.isEmpty {
                    Text(note)
                        .font(.body)
                        .foregroundStyle(text.opacity(0.92))
                        .lineLimit(5)
                }
                if let by = first.createdBy, !by.isEmpty {
                    Text(tr("Saved by \(by)", "حفظها \(by)"))
                        .font(.caption)
                        .foregroundStyle(text.opacity(0.65))
                }
            }
            .multilineTextAlignment(.center)
        } else {
            VStack(spacing: 18) {
                Text(item.kind.prompt.text)
                    .font(.body)
                    .foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                Button {
                    Haptics.tap()
                    editing = true
                } label: {
                    Label(tr("Save this first", "احفظ هذه اللحظة"), systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle(tint: ReelTint.strong(item.tint)))
            }
        }
    }

    private func topBar(_ item: ReelItem, onPhoto: Bool) -> some View {
        HStack {
            GlassCircleButton(systemImage: "xmark", onPhoto: onPhoto, label: tr("Close", "إغلاق")) { dismiss() }
            Spacer()
            if item.isSaved {
                GlassCircleButton(systemImage: "pencil", onPhoto: onPhoto, label: tr("Edit", "تعديل")) { editing = true }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }
}

/// A round floating button that reads on a photo or on a light page.
struct GlassCircleButton: View {
    let systemImage: String
    let onPhoto: Bool
    let label: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(onPhoto ? Color.white : Palette.ink)
                .frame(width: 44, height: 44)
                .background { background }
                .contentShape(Circle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private var background: some View {
        if #available(iOS 26.0, *) {
            Circle().fill(.clear).glassEffect(.regular, in: Circle())
        } else {
            Circle().fill(onPhoto ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Palette.surface.opacity(0.85)))
        }
    }
}
