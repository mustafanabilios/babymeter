import SwiftUI
import UIKit

// Posters exported from the end of the Firsts reel. Two styles:
//  • Book — the 20 firsts in a grid, each in its own place (like a sticker album), with the
//    baby's name across the middle. Free, with a small "Made with BabyMeter" line.
//  • Age — the photos packed into the shape of the baby's age ("1 YEAR of firsts"). Plus.
// Both are laid out on a 1600 × 2000 pt canvas and rendered at 1.5× = 2400 × 3000 px,
// which prints at 8 × 10 in (20 × 25 cm).

enum PosterStyle: String, CaseIterable, Identifiable {
    case book, age
    var id: String { rawValue }
    var title: String {
        switch self {
        case .book: return tr("Book", "الكتاب")
        case .age: return tr("Age", "العمر")
        }
    }
    var needsPlus: Bool { self == .age }
}

enum PosterCanvas {
    static let size = CGSize(width: 1600, height: 2000)
    static let scale: CGFloat = 1.5
}

// MARK: - Content

/// Everything a poster needs, gathered once from the baby's book.
struct PosterContent {
    enum Unit { case days, weeks, months, years }

    let name: String
    let birth: Date
    let isGirl: Bool
    let ageMonths: Double
    /// The 20 firsts in catalog order: each first keeps its own place on the poster.
    let pages: [ReelItem]
    let filled: Int
    /// Photos for the age collage: firsts, then everyday moments, then the profile photo.
    let photos: [UIImage]
    let ageValue: Int
    let ageUnit: Unit
    let seed: UInt64

    @MainActor
    init(baby: Baby, now: Date = Date()) {
        name = baby.displayName
        birth = baby.birth
        isGirl = baby.isGirl
        ageMonths = baby.age.developmentalMonths

        var byKind: [String: FirstMoment] = [:]
        for first in baby.firstList where first.catalogItem != nil {
            if let k = first.kind, byKind[k] == nil { byKind[k] = first }
        }
        pages = FirstsCatalog.all.enumerated().map {
            ReelItem(id: $0.element.id, kind: $0.element, first: byKind[$0.element.id], tint: $0.offset)
        }
        filled = byKind.count

        var images: [UIImage] = []
        for page in pages { if let img = page.photo(maxSide: 700) { images.append(img) } }
        for first in baby.firstList where first.catalogItem == nil {
            if let img = ImageTools.thumbnail(for: first.photo, key: first.cacheKey, maxSide: 700) { images.append(img) }
        }
        for moment in baby.momentList {
            if images.count >= 90 { break }
            for item in moment.storyItems {
                if let img = item.image(maxSide: 700) { images.append(img) }
            }
        }
        if let img = ImageTools.thumbnail(for: baby.photo, key: baby.cacheKey, maxSide: 700) { images.append(img) }
        photos = images

        let cal = Calendar.current
        let parts = cal.dateComponents([.year, .month], from: baby.birth, to: now)
        let days = max(0, cal.dateComponents([.day], from: baby.birth, to: now).day ?? 0)
        if let y = parts.year, y >= 1 {
            ageValue = min(y, 99); ageUnit = .years
        } else if let m = parts.month, m >= 1 {
            ageValue = m; ageUnit = .months
        } else if days >= 14 {
            ageValue = days / 7; ageUnit = .weeks
        } else {
            ageValue = max(1, days); ageUnit = .days
        }

        var hash: UInt64 = 1469598103934665603
        for byte in (baby.uuid?.uuidString ?? baby.displayName).utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
        seed = hash
    }

    /// "OSAMA'S / FIRSTS" or "أوائل / أسامة".
    var bookTitle: String {
        L10n.isArabic ? "أوائل\n\(name)" : "\(name.uppercased())'S\nFIRSTS"
    }

    var bornLine: String {
        let f = DateFormatter()
        f.locale = L10n.locale
        f.setLocalizedDateFormatFromTemplate("EEEE")
        let weekday = f.string(from: birth)
        if L10n.isArabic {
            return "\(isGirl ? "وُلدت" : "وُلد") يوم \(weekday) · \(birth.longText)"
        }
        return "Born \(weekday) · \(birth.longText)".uppercased()
    }

    var countLine: String {
        tr("\(filled) of \(pages.count) firsts so far", "\(filled) من \(pages.count) من الأوائل حتى الآن")
    }

    /// The word that goes with the big number: "YEAR", "MONTHS"…
    var ageWord: String {
        let one = ageValue == 1
        switch ageUnit {
        case .years: return one ? "YEAR" : "YEARS"
        case .months: return one ? "MONTH" : "MONTHS"
        case .weeks: return "WEEKS"
        case .days: return one ? "DAY" : "DAYS"
        }
    }

    /// Arabic letters join, so the Arabic poster writes the age as one line instead.
    var arabicAgeLine: String {
        let n = ageValue
        let amount: String
        switch ageUnit {
        case .years: amount = Count.years(n)
        case .months: amount = Count.months(n)
        case .weeks: amount = Count.weeks(n)
        case .days: amount = Count.days(n)
        }
        return "\(amount) من الأوائل"
    }
}

// MARK: - Poster

struct PosterView: View {
    let style: PosterStyle
    let content: PosterContent
    let watermark: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.linen
            switch style {
            case .book: BookPoster(content: content)
            case .age: AgePoster(content: content)
            }
            if watermark {
                Text(tr("Made with BabyMeter", "صُنع بتطبيق BabyMeter"))
                    .font(.system(size: 14, weight: .medium))
                    .tracking(L10n.isArabic ? 0 : 2.8)
                    .textCase(L10n.isArabic ? nil : .uppercase)
                    .foregroundStyle(Palette.inkFaint)
                    .padding(.bottom, 36)
            }
        }
        .frame(width: PosterCanvas.size.width, height: PosterCanvas.size.height)
        .clipped()
    }
}

// MARK: Book

private struct BookPoster: View {
    let content: PosterContent

    private let gap: CGFloat = 28
    private var cardWidth: CGFloat { (PosterCanvas.size.width - 160 - gap * 4) / 5 }

    var body: some View {
        VStack(spacing: gap) {
            row(0..<5)
            row(5..<10)
            band.frame(maxHeight: .infinity)
            row(10..<15)
            row(15..<20)
        }
        .padding(.top, 84)
        .padding(.horizontal, 80)
        .padding(.bottom, 96)
    }

    private func row(_ range: Range<Int>) -> some View {
        HStack(spacing: gap) {
            ForEach(range, id: \.self) { i in
                if i < content.pages.count { card(content.pages[i]) }
            }
        }
    }

    private func card(_ item: ReelItem) -> some View {
        let w = cardWidth
        let h = (w * 1.04).rounded()
        let photo = item.photo(maxSide: 700)
        let caption = item.isSaved ? item.caption(birth: content.birth, ageMonths: content.ageMonths) : tr("Soon", "قريبًا")
        return ZStack(alignment: .bottom) {
            ReelBackdrop(item: item, rendered: photo, iconSize: w * 0.36, iconLift: h * 0.1)
            ReelTitle(caption: caption, title: item.title, onPhoto: photo != nil, accent: ReelTint.strong(item.tint),
                      titleSize: 27, captionSize: 9.5, lines: 1, stacked: false)
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var band: some View {
        VStack(spacing: 0) {
            Text(content.bookTitle)
                .font(.system(size: 150, weight: .black).width(.expanded))
                .tracking(L10n.isArabic ? 0 : 4.5)
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.4)
            Capsule()
                .fill(Palette.clay)
                .frame(width: 56, height: 3)
                .padding(.top, 34)
            Text(content.bornLine)
                .font(.system(size: 21, weight: .semibold))
                .tracking(L10n.isArabic ? 0 : 6.3)
                .foregroundStyle(Palette.inkSoft)
                .padding(.top, 40)
            Text(L10n.isArabic ? content.countLine : content.countLine.uppercased())
                .font(.system(size: 16, weight: .medium))
                .tracking(L10n.isArabic ? 0 : 2.9)
                .foregroundStyle(Palette.inkFaint)
                .padding(.top, 14)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

// MARK: Age

private struct AgePoster: View {
    let content: PosterContent

    var body: some View {
        let digits = Array(String(content.ageValue)).compactMap { PosterDigits.mask[$0] }
        let cols = digits.count * PosterDigits.columns + max(0, digits.count - 1) * 2
        let rows = PosterDigits.rows
        let arabic = L10n.isArabic
        // Unit size: fit the collage (and, in English, the vertical word) inside the margins.
        let u = min(80, 1300 / (CGFloat(cols) + (arabic ? 0 : 2.7)), 1440 / CGFloat(rows))
        let tiles = PosterPacker.pack(digits: digits, seed: content.seed)

        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: u * 0.33) {
                collage(tiles: tiles, u: u, cols: cols, rows: rows)
                if !arabic { word(u: u) }
            }
            .environment(\.layoutDirection, .leftToRight)
            if arabic {
                Text(content.arabicAgeLine)
                    .font(.system(size: 64, weight: .bold, design: .serif))
                    .foregroundStyle(Palette.clay)
                    .padding(.top, 34)
            }
            Text(content.name)
                .font(arabic ? .system(size: 112, weight: .semibold, design: .serif)
                             : .system(size: 112, weight: .medium, design: .serif).italic())
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(.top, 40)
                .padding(.horizontal, 120)
            Text(content.bornLine)
                .font(.system(size: 21, weight: .semibold))
                .tracking(arabic ? 0 : 6.3)
                .foregroundStyle(Palette.inkSoft)
                .padding(.top, 26)
            Spacer(minLength: 0)
            Color.clear.frame(height: 70)
        }
        .multilineTextAlignment(.center)
    }

    private func collage(tiles: [PosterTile], u: CGFloat, cols: Int, rows: Int) -> some View {
        let gap = u * 0.1
        let photoSlots = PosterPacker.photoSlots(tiles: tiles, photos: content.photos.count, seed: content.seed)
        let waiting = content.pages.filter { !$0.isSaved }
        let iconPool = waiting.isEmpty ? content.pages : waiting
        return ZStack(alignment: .topLeading) {
            ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                let w = CGFloat(tile.w) * u - gap
                let h = CGFloat(tile.h) * u - gap
                Group {
                    if let slot = photoSlots[index] {
                        Color.clear.overlay {
                            Image(uiImage: content.photos[slot]).resizable().scaledToFill()
                        }
                    } else {
                        let page = iconPool[index % iconPool.count]
                        ZStack {
                            ReelTint.soft(page.tint + index)
                            if index % 2 == 0 {
                                BMIconView(icon: page.icon, size: min(w, h) * 0.5,
                                           color: ReelTint.strong(page.tint + index).opacity(0.8), weight: 1.3)
                            }
                        }
                    }
                }
                .frame(width: w, height: h)
                .clipShape(RoundedRectangle(cornerRadius: u * 0.125, style: .continuous))
                .offset(x: CGFloat(tile.col) * u, y: CGFloat(tile.row) * u)
            }
        }
        .frame(width: CGFloat(cols) * u, height: CGFloat(rows) * u, alignment: .topLeading)
    }

    private func word(u: CGFloat) -> some View {
        let size = u * 1.475
        return VStack(alignment: .leading, spacing: u * 0.25) {
            VStack(spacing: 0) {
                ForEach(Array(content.ageWord.enumerated()), id: \.offset) { _, letter in
                    Text(String(letter))
                        .font(.system(size: size, weight: .black).width(.expanded))
                        .foregroundStyle(Palette.ink)
                        .frame(height: size * 1.24)
                }
            }
            .frame(width: u * 2.1)
            Text("of firsts")
                .font(.system(size: u * 0.9, weight: .medium, design: .serif).italic())
                .foregroundStyle(Palette.clay)
                .fixedSize()
                .offset(x: -u * 0.2)
        }
        .frame(width: u * 2.375, alignment: .leading)
    }
}

// MARK: - Digit shapes and packing

/// Blocky 5 × 9 digits. Each glyph cell becomes 2 × 2 tile cells, so a digit is 10 × 18.
enum PosterDigits {
    static let columns = 10
    static let rows = 18

    private static let glyphs: [Character: [String]] = [
        "0": [".XXX.", "XX.XX", "XX.XX", "XX.XX", "XX.XX", "XX.XX", "XX.XX", "XX.XX", ".XXX."],
        "1": ["..XX.", ".XXX.", "XXXX.", "..XX.", "..XX.", "..XX.", "..XX.", "..XX.", "XXXXX"],
        "2": [".XXX.", "XX.XX", "...XX", "...XX", "..XX.", ".XX..", "XX...", "XX...", "XXXXX"],
        "3": ["XXXX.", "...XX", "...XX", "...XX", ".XXX.", "...XX", "...XX", "...XX", "XXXX."],
        "4": ["...XX", "..XXX", ".XXXX", "XX.XX", "XX.XX", "XXXXX", "...XX", "...XX", "...XX"],
        "5": ["XXXXX", "XX...", "XX...", "XXXX.", "...XX", "...XX", "...XX", "XX.XX", ".XXX."],
        "6": [".XXX.", "XX...", "XX...", "XXXX.", "XX.XX", "XX.XX", "XX.XX", "XX.XX", ".XXX."],
        "7": ["XXXXX", "...XX", "...XX", "..XX.", "..XX.", ".XX..", ".XX..", ".XX..", ".XX.."],
        "8": [".XXX.", "XX.XX", "XX.XX", ".XXX.", "XX.XX", "XX.XX", "XX.XX", "XX.XX", ".XXX."],
        "9": [".XXX.", "XX.XX", "XX.XX", "XX.XX", ".XXXX", "...XX", "...XX", "...XX", ".XXX."],
    ]

    /// Filled tile cells (row, column) for each digit, on its own 10 × 18 grid.
    static let mask: [Character: Set<PosterCell>] = glyphs.mapValues { lines in
        var cells = Set<PosterCell>()
        for (r, line) in lines.enumerated() {
            for (c, ch) in line.enumerated() where ch == "X" {
                for dr in 0..<2 { for dc in 0..<2 { cells.insert(PosterCell(row: r * 2 + dr, col: c * 2 + dc)) } }
            }
        }
        return cells
    }
}

struct PosterCell: Hashable {
    let row: Int
    let col: Int
}

struct PosterTile {
    let row: Int
    let col: Int
    let h: Int
    let w: Int
    var area: Int { h * w }
}

/// Small deterministic generator, so a baby's poster looks the same every time.
struct PosterRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

enum PosterPacker {
    /// Fills each digit with tiles of mixed sizes, digits side by side with a 2-cell gap.
    static func pack(digits: [Set<PosterCell>], seed: UInt64) -> [PosterTile] {
        var rng = PosterRandom(state: seed)
        var free = Set<PosterCell>()
        for (i, mask) in digits.enumerated() {
            let shift = i * (PosterDigits.columns + 2)
            for cell in mask { free.insert(PosterCell(row: cell.row, col: cell.col + shift)) }
        }
        let width = digits.count * (PosterDigits.columns + 2)
        let options: [(Int, Int)] = Array(repeating: (2, 2), count: 4) + [(1, 2), (2, 1), (1, 2), (2, 1), (1, 2), (2, 1)]
            + [(1, 1), (1, 1), (1, 1), (3, 2), (2, 3)]
        var tiles: [PosterTile] = []
        for r in 0..<PosterDigits.rows {
            for c in 0..<width where free.contains(PosterCell(row: r, col: c)) {
                for (h, w) in options.shuffled(using: &rng) + [(1, 1)] {
                    var cells: [PosterCell] = []
                    for dr in 0..<h { for dc in 0..<w { cells.append(PosterCell(row: r + dr, col: c + dc)) } }
                    if cells.allSatisfy({ free.contains($0) }) {
                        cells.forEach { free.remove($0) }
                        tiles.append(PosterTile(row: r, col: c, h: h, w: w))
                        break
                    }
                }
            }
        }
        return tiles
    }

    /// Which tiles get a photo (by photo index). Bigger tiles get photos first.
    static func photoSlots(tiles: [PosterTile], photos: Int, seed: UInt64) -> [Int: Int] {
        guard photos > 0 else { return [:] }
        var rng = PosterRandom(state: seed &+ 7)
        let order = tiles.indices.shuffled(using: &rng).sorted { tiles[$0].area > tiles[$1].area }
        var slots: [Int: Int] = [:]
        // Leave a few soft tiles even when there are plenty of photos: they keep the poster calm.
        let count = min(photos, tiles.count - tiles.count / 6)
        for (n, index) in order.prefix(count).enumerated() { slots[index] = n }
        return slots
    }
}

// MARK: - Export sheet

struct PosterSheet: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var style: PosterStyle = .book
    @State private var content: PosterContent?
    @State private var rendered: UIImage?
    @State private var savedToPhotos = false

    private var locked: Bool { style.needsPlus && !store.isPremium }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    FluidSegmented(options: PosterStyle.allCases.map { (value: $0, title: $0.title) }, selection: $style)
                    preview
                    actions
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(tr("Poster", "البوستر"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Close", "إغلاق")) { dismiss() } }
            }
            .task(id: "\(style.rawValue)-\(store.isPremium)") {
                rendered = nil
                savedToPhotos = false
                try? await Task.sleep(for: .milliseconds(60))
                render()
            }
            .sensoryFeedback(.success, trigger: savedToPhotos)
        }
        .paywallHost()
    }

    private var preview: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let rendered {
                    Image(uiImage: rendered)
                        .resizable()
                        .scaledToFit()
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                } else {
                    Palette.linen
                        .aspectRatio(PosterCanvas.size.width / PosterCanvas.size.height, contentMode: .fit)
                        .overlay { ProgressView() }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.14), radius: 24, y: 12)

            if locked {
                Label("Plus", systemImage: "lock.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.onAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Palette.clay, in: Capsule())
                    .padding(12)
            }
        }
        .animation(Motion.gentle, value: rendered == nil)
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 12) {
            if locked {
                Button {
                    state.paywallReason = .poster
                } label: {
                    Label(tr("Unlock with Plus", "افتح مع بلس"), systemImage: "sparkles")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else if let rendered {
                Button {
                    ShareSheet.present([rendered]) { done in
                        if done { ReviewPrompt.shared.happyMoment(weight: 2, after: 1.2) }
                    }
                } label: {
                    Label(tr("Share or print", "شارك أو اطبع"), systemImage: "square.and.arrow.up")
                }
                .buttonStyle(PrimaryButtonStyle())
                Button {
                    shareStory(rendered)
                } label: {
                    Label(tr("Share to Stories", "شارك في الستوري"), systemImage: "rectangle.portrait.on.rectangle.portrait.angled")
                }
                .buttonStyle(SoftButtonStyle())
                Button {
                    UIImageWriteToSavedPhotosAlbum(rendered, nil, nil, nil)
                    savedToPhotos = true
                    ReviewPrompt.shared.happyMoment(weight: 2, after: 1.6)
                } label: {
                    Label(savedToPhotos ? tr("Saved to Photos", "حُفظ في الصور") : tr("Save to Photos", "احفظ في الصور"),
                          systemImage: savedToPhotos ? "checkmark" : "arrow.down.to.line")
                }
                .buttonStyle(SoftButtonStyle())
                .disabled(savedToPhotos)
            }
            Text(tr("2400 × 3000 px · prints at 8 × 10 in (20 × 25 cm)", "2400 × 3000 بكسل · للطباعة بمقاس 20 × 25 سم"))
                .font(.caption)
                .foregroundStyle(Palette.inkFaint)
            if style == .book && !store.isPremium {
                Button(tr("Remove the BabyMeter line with Plus", "احذف سطر BabyMeter مع بلس")) {
                    state.paywallReason = .poster
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.clay)
            }
        }
    }

    /// A 9:16 card (1080 × 1920) built around the poster, sized for Instagram, WhatsApp and Snapchat stories.
    @MainActor
    private func shareStory(_ poster: UIImage) {
        let card = PosterStoryCard(poster: poster, name: baby.displayName, age: baby.age.text)
            .environment(\.layoutDirection, state.layoutDirection)
            .environment(\.locale, L10n.locale)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(width: 360, height: 640)
        guard let image = renderer.uiImage else { return }
        ShareSheet.present([image]) { done in
            if done { ReviewPrompt.shared.happyMoment(weight: 2, after: 1.2) }
        }
    }

    @MainActor
    private func render() {
        let content = self.content ?? PosterContent(baby: baby)
        self.content = content
        let poster = PosterView(style: style, content: content, watermark: style == .book && !store.isPremium)
            .environment(\.layoutDirection, state.layoutDirection)
            .environment(\.locale, L10n.locale)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: poster)
        renderer.scale = PosterCanvas.scale
        renderer.proposedSize = ProposedViewSize(PosterCanvas.size)
        withAnimation(Motion.gentle) { rendered = renderer.uiImage }
    }
}


// MARK: - Story card

/// The poster on a soft 9:16 background, with the baby's name and a small BabyMeter line.
struct PosterStoryCard: View {
    let poster: UIImage
    let name: String
    let age: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.linen, Palette.claySoft], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                Text(tr("THE FIRST YEAR", "السنة الأولى"))
                    .font(.system(size: 10, weight: .bold))
                    .tracking(L10n.isArabic ? 0 : 2.4)
                    .foregroundStyle(Palette.clay)
                    .padding(.top, 54)
                Text(tr("\(name)'s firsts", "أوائل \(name)"))
                    .font(.serifSize(30))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 8)
                    .padding(.horizontal, 24)
                Text(age)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.inkSoft)
                    .padding(.top, 4)
                Spacer(minLength: 18)
                Image(uiImage: poster)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 272)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .shadow(color: Palette.ink.opacity(0.22), radius: 22, y: 14)
                    .rotationEffect(.degrees(L10n.isArabic ? 1.6 : -1.6))
                Spacer(minLength: 18)
                HStack(spacing: 6) {
                    Image(systemName: "heart.fill").font(.system(size: 9))
                    Text(tr("Made with BabyMeter", "صُنع بـ BabyMeter"))
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(Palette.inkSoft)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.white.opacity(0.7), in: Capsule())
                .padding(.bottom, 62)
            }
        }
        .frame(width: 360, height: 640)
    }
}
