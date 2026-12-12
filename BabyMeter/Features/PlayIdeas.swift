import SwiftUI

// MARK: - Today card

/// "Try today": one play idea that changes every day, with its little animation,
/// and a way into every idea for this age.
struct TryTodayCard: View {
    @ObservedObject var baby: Baby
    @State private var showAll = false
    @State private var opened: PlayActivity?
    @State private var doneTick = 0

    private var devMonths: Double { baby.age.developmentalMonths }
    private var babyKey: String { baby.uuid?.uuidString ?? baby.cacheKey }

    var body: some View {
        if let activity = Activities.today(devMonths: devMonths) {
            let done = ActivityLog.isDoneToday(activity.id, baby: babyKey) || doneTick < 0
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Eyebrow(text: tr("Try today", "جرّب اليوم"), tint: Palette.sage)
                            Text(tr("\(activity.minutes) min", "\(activity.minutes) د"))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Palette.sage)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Palette.sage.opacity(0.14), in: Capsule())
                        }
                        Text(activity.title.text)
                            .font(.serif(.title3))
                            .foregroundStyle(Palette.ink)
                        Text(activity.how.text)
                            .font(.subheadline)
                            .foregroundStyle(Palette.ink.opacity(0.85))
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    ActivityArt(motif: activity.motif, size: 84, tint: activity.area.colors.tint, soft: .white.opacity(0.75))
                }
                .contentShape(Rectangle())
                .onTapGesture { opened = activity }

                HStack(spacing: 10) {
                    Button {
                        Haptics.tap()
                        showAll = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(tr("More ideas for \(baby.displayName)", "أفكار أكثر لـ\(baby.displayName)"))
                            Image(systemName: L10n.isArabic ? "arrow.left" : "arrow.right")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.sage)
                    }
                    Spacer()
                    if done {
                        Label(tr("Done today", "تمّت اليوم"), systemImage: "checkmark.circle.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.sage)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
            }
            .card(padding: 20, fill: Palette.sageSoft.opacity(0.7))
            .sheet(isPresented: $showAll, onDismiss: { doneTick += 1 }) {
                PlayIdeasView(baby: baby)
            }
            .sheet(item: $opened, onDismiss: { doneTick += 1 }) { a in
                NavigationStack { PlayIdeaDetail(activity: a, baby: baby) }
            }
            .id(doneTick)
        }
    }
}

// MARK: - All ideas for this age

struct PlayIdeasView: View {
    @ObservedObject var baby: Baby
    @Environment(\.dismiss) private var dismiss
    @State private var area: PlayActivity.Area?

    private var devMonths: Double { baby.age.developmentalMonths }
    private var babyKey: String { baby.uuid?.uuidString ?? baby.cacheKey }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header.reveal(0)
                    if let today = Activities.today(devMonths: devMonths) {
                        NavigationLink { PlayIdeaDetail(activity: today, baby: baby) } label: { featured(today) }
                            .buttonStyle(.plain)
                            .reveal(1)
                    }
                    filters.reveal(2)
                    grid(Activities.forAge(devMonths: devMonths).filter { area == nil || $0.area == area })
                        .reveal(3)
                    if let next = Activities.next(devMonths: devMonths) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(tr("Coming up at \(next.months) months", "قريبًا بعمر \(next.months) شهرًا"))
                                .font(.serif(.title3))
                            Text(tr("A peek at what's next. Try them when they feel right.", "لمحة عما هو قادم. جرّبها حين تشعر أنها مناسبة."))
                                .font(.footnote).foregroundStyle(Palette.inkSoft)
                            grid(next.items)
                        }
                        .reveal(4)
                    }
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.bottom, 30)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(tr("Play ideas", "أفكار للعب"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } } }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("For \(baby.displayName) this month", "لـ\(baby.displayName) هذا الشهر"))
                .font(.serifSize(30))
                .foregroundStyle(Palette.ink)
            Text(tr("Short, everyday play that builds the skills of this age. A few minutes is plenty.",
                    "لعب يومي قصير يبني مهارات هذا العمر. بضع دقائق تكفي."))
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
            let done = ActivityLog.count(baby: babyKey)
            if done > 0 {
                Label(tr("\(done) ideas tried together", "جرّبتما \(done) فكرة معًا"), systemImage: "heart.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.clay)
                    .padding(.top, 2)
            }
        }
        .padding(.top, 8)
    }

    private func featured(_ a: PlayActivity) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ActivityArt(motif: a.motif, size: 150, tint: a.area.colors.tint, soft: a.area.colors.soft)
                .frame(maxWidth: .infinity)
            Eyebrow(text: tr("Today's pick", "اختيار اليوم"), tint: Palette.sage)
            Text(a.title.text).font(.serif(.title2)).foregroundStyle(Palette.ink)
            Text(a.how.text).font(.subheadline).foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 20)
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(nil, tr("All", "الكل"))
                ForEach(PlayActivity.Area.allCases, id: \.self) { a in chip(a, a.title) }
            }
        }
    }

    private func chip(_ value: PlayActivity.Area?, _ label: String) -> some View {
        let on = area == value
        return Button {
            Haptics.tap()
            withAnimation(Motion.snappy) { area = value }
        } label: {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(on ? Palette.onAccent : Palette.inkSoft)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(on ? Palette.sage : Palette.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: on ? 0 : 0.5))
        }
        .buttonStyle(.plain)
    }

    private func grid(_ items: [PlayActivity]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(items) { a in
                NavigationLink { PlayIdeaDetail(activity: a, baby: baby) } label: { tile(a) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func tile(_ a: PlayActivity) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ActivityArt(motif: a.motif, size: 64, tint: a.area.colors.tint, soft: a.area.colors.soft)
            Text(a.title.text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Text(a.area.title)
                Text("·")
                Text(tr("\(a.minutes) min", "\(a.minutes) د"))
                Spacer(minLength: 0)
                if ActivityLog.isDoneToday(a.id, baby: babyKey) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.sage)
                }
            }
            .font(.caption)
            .foregroundStyle(Palette.inkSoft)
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .card(padding: 14)
    }
}

// MARK: - One idea

struct PlayIdeaDetail: View {
    let activity: PlayActivity
    @ObservedObject var baby: Baby
    @Environment(\.dismiss) private var dismiss
    @State private var done = false

    private var babyKey: String { baby.uuid?.uuidString ?? baby.cacheKey }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ActivityArt(motif: activity.motif, size: 210, tint: activity.area.colors.tint, soft: activity.area.colors.soft)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .reveal(0)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Eyebrow(text: activity.area.title, tint: activity.area.colors.tint)
                        Text("·").foregroundStyle(Palette.inkFaint)
                        Eyebrow(text: tr("\(activity.minutes) minutes", "\(activity.minutes) دقائق"))
                    }
                    Text(activity.title.text).font(.serifSize(30)).foregroundStyle(Palette.ink)
                }
                .reveal(1)
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("How", "كيف")).font(.headline)
                    Text(activity.how.text).font(.body).foregroundStyle(Palette.ink.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .card(padding: 18)
                .reveal(2)
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "sparkles").foregroundStyle(Palette.butter)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tr("Why it helps", "لماذا يفيد")).font(.headline)
                        Text(activity.why.text).font(.subheadline).foregroundStyle(Palette.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .card(padding: 18, fill: Palette.butterSoft.opacity(0.6))
                .reveal(3)
                Button {
                    guard !done else { return }
                    ActivityLog.markDone(activity.id, baby: babyKey)
                    withAnimation(Motion.bouncy) { done = true }
                    Celebrations.shared.celebrate(tr("Lovely play time!", "وقت لعب جميل!"), subtitle: activity.title.text)
                } label: {
                    Label(done ? tr("Done today", "تمّت اليوم") : tr("We tried it", "جرّبناها"),
                          systemImage: done ? "checkmark.circle.fill" : "heart")
                }
                .buttonStyle(PrimaryButtonStyle(tint: done ? Palette.sage : Palette.clay))
                .reveal(4)
                Text(tr("Every baby has their own pace. If it doesn't click today, try again in a week.",
                        "لكل طفل إيقاعه. إن لم تنجح اليوم، جرّبها بعد أسبوع."))
                    .font(.footnote)
                    .foregroundStyle(Palette.inkFaint)
            }
            .padding(.horizontal, Metrics.pad)
            .padding(.bottom, 30)
            .readableWidth()
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { done = ActivityLog.isDoneToday(activity.id, baby: babyKey) }
    }
}
