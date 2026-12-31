import CoreData
import SwiftUI
import TipKit

/// One search for the whole app: moments, firsts, skills, the guide and play ideas,
/// in Arabic or English, by word or by age ("6 months", "شهر ٦").
struct SearchView: View {
    @ObservedObject var baby: Baby
    /// Pre-filled by the screenshot workflow only.
    var initialQuery: String = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store

    @State private var query = ""
    @State private var results = SearchResults()
    @State private var recents = RecentSearches.all
    @State private var target: SearchTarget?
    @State private var showVisit = false
    @FocusState private var focused: Bool

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if trimmed.isEmpty { idle } else { found }
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.top, 8)
                .padding(.bottom, 40)
                .readableWidth()
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .screenBackground()
        .task(id: query) {
            try? await Task.sleep(for: .milliseconds(110))
            guard !Task.isCancelled else { return }
            results = SearchEngine.search(query, baby: baby)
        }
        .onAppear {
            if !initialQuery.isEmpty { query = initialQuery }
            focused = !ScreenshotMode.isActive
            Task { await SearchTip.opened.donate() }
        }
        .searchDestinations($target, baby: baby)
        .sheet(isPresented: $showVisit) { DoctorVisitView(baby: baby) }
        .paywallHost()
    }

    // MARK: Field

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("Search", "بحث"))
                    .font(.serifSize(30))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Button(tr("Done", "تم")) { dismiss() }
                    .font(.headline)
                    .foregroundStyle(Palette.clay)
            }
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Palette.inkFaint)
                TextField(tr("Moments, skills, fever, 6 months…", "لحظات، مهارات، حرارة، شهر ٦…"), text: $query)
                    .focused($focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit { remember() }
                    .foregroundStyle(Palette.ink)
                if !query.isEmpty {
                    Button { query = ""; focused = true } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.inkFaint)
                    }
                    .accessibilityLabel(tr("Clear", "مسح"))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Palette.sunken, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(.horizontal, Metrics.pad)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .readableWidth()
    }

    // MARK: Before typing

    @ViewBuilder
    private var idle: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(tr("For \(baby.displayName) now", "لعمر \(baby.displayName) الآن"))
            ChipFlow(spacing: 8) {
                ForEach(SearchEngine.suggestions(for: baby), id: \.self) { s in
                    Button { query = s; remember(s) } label: { chip(s) }
                        .buttonStyle(.pressable)
                }
            }
        }
        if !recents.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    sectionTitle(tr("Recent", "آخر عمليات البحث"))
                    Spacer()
                    Button(tr("Clear", "مسح")) {
                        RecentSearches.clear()
                        withAnimation { recents = [] }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.clay)
                }
                VStack(spacing: 0) {
                    ForEach(recents, id: \.self) { r in
                        Button { query = r } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.arrow.circlepath").foregroundStyle(Palette.inkFaint)
                                Text(r).foregroundStyle(Palette.ink)
                                Spacer()
                            }
                            .font(.subheadline)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if r != recents.last { Divider().overlay(Palette.hairline).padding(.leading, 44) }
                    }
                }
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
            }
        }
        emergencyRow
    }

    private var emergencyRow: some View {
        Button { target = .emergency } label: {
            HStack(spacing: 12) {
                Image(systemName: "cross.case.fill").foregroundStyle(Palette.alert)
                Text(tr("When to get help right away", "متى تطلب المساعدة فورًا"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Spacer()
                chevron
            }
            .card(padding: 14, fill: Palette.alertSoft.opacity(0.6))
        }
        .buttonStyle(.pressable)
    }

    // MARK: Results

    @ViewBuilder
    private var found: some View {
        if let sign = results.danger { dangerCard(sign) }
        if SearchEngine.pointsToVisitKit(query) {
            Button { remember(); showVisit = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "stethoscope").foregroundStyle(Palette.sky)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Doctor visit and sick day log", "زيارة الطبيب وسجل المرض"))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        Text(tr("Temperatures, medicines, questions and a report for the doctor", "الحرارة والأدوية والأسئلة وتقرير للطبيب"))
                            .font(.caption).foregroundStyle(Palette.inkSoft)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer()
                    chevron
                }
                .card(padding: 14, fill: Palette.skySoft.opacity(0.7))
            }
            .buttonStyle(.pressable)
        }
        if let month = results.month {
            Text(tr("Everything from month \(month)", "كل ما يخص الشهر \(month)"))
                .font(.serif(.title3))
                .foregroundStyle(Palette.ink)
        }
        if results.isEmpty && results.danger == nil {
            ContentUnavailableView {
                Label(tr("Nothing found", "لا نتائج"), systemImage: "magnifyingglass")
            } description: {
                Text(tr("Try another word, or an age like \"6 months\". If you're worried about \(baby.displayName), call the doctor. That's always the right call.",
                        "جرّب كلمة أخرى، أو عمرًا مثل «شهر ٦». وإن كنت قلقًا على \(baby.displayName)، اتصل بالطبيب، هذا دائمًا القرار الصحيح."))
            }
            .padding(.top, 30)
        }
        if !results.moments.isEmpty || !results.firsts.isEmpty { memories }
        if !results.milestones.isEmpty { milestones }
        if !results.foods.isEmpty { foods }
        if !results.articles.isEmpty { guide }
        if !results.play.isEmpty { play }
    }

    private func dangerCard(_ sign: LText) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(tr("Get help right away", "اطلب المساعدة فورًا"), systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(Palette.alert)
            Text(sign.text)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(tr("Call your local emergency number or your baby's doctor now.", "اتصل برقم الطوارئ المحلي أو بطبيب طفلك الآن."))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.inkSoft)
            Button { target = .emergency } label: {
                HStack {
                    Text(tr("All emergency signs", "كل علامات الطوارئ"))
                    Spacer()
                    chevron
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.alert)
            }
            .buttonStyle(.plain)
        }
        .card(padding: 16, fill: Palette.alertSoft)
        .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(Palette.alert.opacity(0.35), lineWidth: 1))
        .sensoryFeedback(.warning, trigger: results.danger)
        .accessibilityElement(children: .combine)
    }

    private var memories: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(tr("Moments and firsts", "اللحظات والأوائل"))
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(results.moments, id: \.objectID) { m in
                        Button { open(.moment(m.objectID)) } label: {
                            memoryCard(photo: m.photo, key: m.cacheKey, symbol: "photo",
                                       title: (m.note ?? "").isEmpty ? tr("A moment", "لحظة") : (m.note ?? ""),
                                       subtitle: m.date.map { BabyAge.text(birthDate: baby.birth, at: $0) } ?? "",
                                       tint: 0)
                        }
                        .buttonStyle(.pressable)
                    }
                    ForEach(results.firsts) { item in
                        Button { open(.first(item.id)) } label: {
                            memoryCard(photo: item.first?.photo, key: item.first?.cacheKey ?? item.id, symbol: item.kind.symbol,
                                       title: item.first?.title ?? item.kind.title.text,
                                       subtitle: item.first?.date.map { BabyAge.text(birthDate: baby.birth, at: $0) } ?? tr("Not saved yet", "لم تُحفظ بعد"),
                                       tint: item.tint)
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(.horizontal, Metrics.pad)
            }
            .padding(.horizontal, -Metrics.pad)
        }
    }

    private func memoryCard(photo: Data?, key: String, symbol: String, title: String, subtitle: String, tint: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                ReelTint.soft(tint)
                if photo != nil {
                    BabyPhoto(data: photo, name: title, key: key + "-search", size: 132, cornerRadius: 12)
                } else {
                    Image(systemName: symbol).font(.title2).foregroundStyle(ReelTint.strong(tint))
                }
            }
            .frame(width: 132, height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
                .lineLimit(1)
        }
        .frame(width: 132, alignment: .leading)
        .padding(10)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var milestones: some View {
        let current = Milestones.currentCheckpoint(devMonths: baby.age.developmentalMonths)
        return VStack(alignment: .leading, spacing: 10) {
            sectionTitle(tr("Skills", "المهارات"))
            VStack(spacing: 0) {
                ForEach(results.milestones) { m in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(tr("By \(Milestones.label(m.months))", "بعمر \(Milestones.label(m.months))"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(m.area.tint)
                        if m.months > current && !store.isPremium {
                            Button { state.paywallReason = .milestones } label: {
                                HStack(alignment: .top) {
                                    Text(m.text.text).font(.subheadline).foregroundStyle(Palette.ink)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(Palette.inkFaint)
                                }
                            }
                            .buttonStyle(.plain)
                        } else {
                            MilestoneRow(baby: baby, milestone: m, compact: true)
                        }
                    }
                    .padding(14)
                    if m.id != results.milestones.last?.id { Divider().overlay(Palette.hairline) }
                }
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
        }
    }

    private var guide: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(tr("Guide", "الدليل"))
            VStack(spacing: 0) {
                ForEach(results.articles) { a in
                    Button { open(.article(a.id)) } label: {
                        HStack(spacing: 12) {
                            Circle().fill(a.verdict.tint).frame(width: 8, height: 8)
                            Text(a.question.text)
                                .font(.subheadline)
                                .foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            if !a.isFree && !store.isPremium {
                                Image(systemName: "lock.fill").font(.caption2).foregroundStyle(Palette.inkFaint)
                            }
                            chevron
                        }
                        .padding(.vertical, 14)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if a.id != results.articles.last?.id { Divider().overlay(Palette.hairline).padding(.leading, 36) }
                }
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
            Text(tr("If you're worried, call your baby's doctor.", "إذا قلقت، راجع طبيب طفلك."))
                .font(.caption)
                .foregroundStyle(Palette.inkFaint)
                .padding(.horizontal, 4)
        }
    }

    private var play: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(tr("Play ideas", "أفكار للعب"))
            VStack(spacing: 0) {
                ForEach(results.play) { p in
                    Button { open(.play(p.id)) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "puzzlepiece.extension").foregroundStyle(Palette.sage)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.title.text).font(.subheadline).foregroundStyle(Palette.ink)
                                Text(tr("\(p.minutes) min · from \(p.months) months", "\(p.minutes) دقائق · من عمر \(p.months) شهرًا"))
                                    .font(.caption).foregroundStyle(Palette.inkSoft)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            chevron
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if p.id != results.play.last?.id { Divider().overlay(Palette.hairline).padding(.leading, 44) }
                }
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
        }
    }

    private var foods: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(tr("How to serve", "كيف تقدّمه"))
            VStack(spacing: 0) {
                ForEach(results.foods) { f in
                    Button { open(.food(f.id)) } label: {
                        HStack(spacing: 12) {
                            Text(f.emoji)
                            Text(f.name.text).font(.subheadline).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                            Spacer(minLength: 8)
                            chevron
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if f.id != results.foods.last?.id { Divider().overlay(Palette.hairline).padding(.leading, 44) }
                }
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
        }
    }

    // MARK: Bits

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Palette.inkSoft)
            .padding(.horizontal, 4)
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.clay)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Palette.claySoft, in: Capsule())
    }

    private var chevron: some View {
        Image(systemName: L10n.isArabic ? "chevron.left" : "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.inkFaint)
    }

    private func open(_ t: SearchTarget) {
        remember()
        focused = false
        Haptics.select()
        target = t
    }

    private func remember(_ text: String? = nil) {
        RecentSearches.add(text ?? query)
        recents = RecentSearches.all
    }
}

// MARK: - Opening what was found

extension View {
    /// Presents a moment, a first, a guide answer, the emergency signs or a play idea.
    func searchDestinations(_ target: Binding<SearchTarget?>, baby: Baby) -> some View {
        modifier(SearchDestinations(target: target, baby: baby))
    }
}

private struct SearchDestinations: ViewModifier {
    @Binding var target: SearchTarget?
    @ObservedObject var baby: Baby

    private var sheetTarget: Binding<SearchTarget?> {
        Binding(get: {
            if case .some(.first) = target { return nil }
            return target
        }, set: { target = $0 })
    }

    private var firstTarget: Binding<OpenFirst?> {
        Binding(get: {
            if case .some(.first(let id)) = target { return OpenFirst(id: id) }
            return nil
        }, set: { if $0 == nil { target = nil } })
    }

    func body(content: Content) -> some View {
        content
            .sheet(item: sheetTarget) { t in sheet(for: t) }
            .fullScreenCover(item: firstTarget) { open in FirstPageView(baby: baby, itemID: open.id) }
    }

    @ViewBuilder
    private func sheet(for t: SearchTarget) -> some View {
        switch t {
        case .moment(let id):
            if let moment = try? baby.managedObjectContext?.existingObject(with: id) as? Moment {
                if moment.mediaCount > 0 {
                    MomentAlbumView(moment: moment, birth: baby.birth)
                } else {
                    MomentEditor(baby: baby, existing: moment)
                }
            }
        case .article(let id):
            if let article = NormalGuide.article(id: id) {
                Wrapped { ArticleView(article: article) }
            }
        case .emergency:
            Wrapped { EmergencyView() }
        case .play(let id):
            if let activity = Activities.activity(id: id) {
                Wrapped { PlayIdeaDetail(activity: activity, baby: baby) }
            }
        case .food(let id):
            if let food = FoodCatalog.food(id) { FoodSheet(baby: baby, food: food) }
        case .first:
            EmptyView()
        }
    }

    /// A navigation bar with Done, for screens that are normally pushed.
    private struct Wrapped<Inner: View>: View {
        @ViewBuilder let inner: () -> Inner
        @Environment(\.dismiss) private var dismiss
        var body: some View {
            NavigationStack {
                inner()
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Done", "تم")) { dismiss() } } }
            }
            .paywallHost()
        }
    }
}

// MARK: - The search button beside the tab bar

struct SearchOrb: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 66, height: 66)
                .background {
                    // Solid, so glass behind it would only be paid for and never seen.
                    Circle().fill(Palette.clay.shadow(.drop(color: .black.opacity(0.14), radius: 12, y: 6)))
                }
                .contentShape(Circle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(tr("Search", "بحث"))
        .accessibilityHint(tr("Find moments, skills and answers", "ابحث عن اللحظات والمهارات والإجابات"))
    }
}

/// Shown once, beside the search button, after a family has saved a few moments.
struct SearchTip: Tip {
    static let opened = Tips.Event(id: "search.opened")
    @Parameter static var savedMoments: Int = 0

    var title: Text { Text(tr("Find any moment", "لاقي أي لحظة")) }
    var message: Text? {
        Text(tr("Search your moments, skills and questions, or an age like \"6 months\".",
                "ابحث في اللحظات والمهارات والأسئلة، أو بعمر مثل «شهر ٦»."))
    }
    var image: Image? { Image(systemName: "magnifyingglass") }

    var rules: [Rule] {
        #Rule(Self.$savedMoments) { $0 >= 5 }
        #Rule(Self.opened) { $0.donations.count == 0 }
    }
}

// MARK: - Chips that wrap

struct ChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}
