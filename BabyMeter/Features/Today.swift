import SwiftUI

/// Today answers three questions in order: who is my baby right now, what is
/// happening this week, and what should I look at or save today.
struct TodayView: View {
    @ObservedObject var baby: Baby
    let babies: [Baby]

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @State private var editingFirst: FirstKind?
    @State private var showMonthCard = false
    @State private var article: NormalArticle?
    @State private var showEmergency = false
    @AppStorage("dismissedFirstPrompts") private var dismissedPromptsRaw = ""

    private var age: BabyAge { baby.age }
    private var guide: GuideEntry { WeeklyGuide.entry(for: age) }

    private var showsBasics: Bool { age.months < 12 || !baby.logList.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    greeting.reveal(0)
                    hero.reveal(1)
                    if showsBasics && (state.concerns.contains(Concern.feeding.rawValue) || state.concerns.contains(Concern.sleep.rawValue) || age.months < 3) {
                        DailyBasicsCard(baby: baby).reveal(2).scrollDepth()
                        thisWeek.reveal(3).scrollDepth()
                    } else {
                        thisWeek.reveal(2).scrollDepth()
                        if showsBasics { DailyBasicsCard(baby: baby).reveal(3).scrollDepth() }
                    }
                    if state.concerns.contains(Concern.memories.rawValue) {
                        firstPrompt.reveal(4).scrollDepth()
                        milestonesCard.reveal(5).scrollDepth()
                    } else {
                        milestonesCard.reveal(4).scrollDepth()
                        firstPrompt.reveal(5).scrollDepth()
                    }
                    tipOfTheDay.reveal(6).scrollDepth()
                    normalNow.reveal(7)
                    countdown.reveal(8).scrollDepth()
                    tryToday.reveal(9).scrollDepth()
                    disclaimer
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.bottom, 30)
                .readableWidth()
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { babyButton }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Haptics.tap()
                        state.showSettings = true
                    } label: {
                        Image(systemName: "person.2.circle")
                            .font(.title3)
                            .foregroundStyle(Palette.ink)
                    }
                    .accessibilityLabel(tr("Family & settings", "العائلة والإعدادات"))
                }
            }
            .sheet(item: $editingFirst) { kind in FirstEditor(baby: baby, kind: kind, existing: baby.first(kind: kind.id)) }
            .sheet(isPresented: $showMonthCard) { MonthCardSheet(baby: baby, month: max(1, age.months)) }
            .sheet(item: $article) { a in NavigationStack { ArticleView(article: a) }.paywallHost() }
            .sheet(isPresented: $showEmergency) { NavigationStack { EmergencyView() } }
            .task { celebrateMonthBirthdayIfNeeded() }
        }
    }

    // MARK: Header

    private var babyButton: some View {
        Button {
            Haptics.tap()
            state.showBabySwitcher = true
        } label: {
            HStack(spacing: 8) {
                BabyPhoto(data: baby.photo, name: baby.displayName, key: baby.cacheKey, size: 28)
                Text(baby.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Palette.inkSoft)
            }
            .padding(.trailing, 4)
        }
        .accessibilityLabel(tr("Switch baby", "تبديل الطفل"))
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.greeting)
                .font(.serif(.title2))
                .foregroundStyle(Palette.ink)
            Text(Date.now.longText)
                .font(.footnote)
                .foregroundStyle(Palette.inkFaint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    /// On a month birthday, celebrate once when Today first opens.
    private func celebrateMonthBirthdayIfNeeded() {
        guard age.isMonthBirthday else { return }
        let key = "celebratedMonth-\(baby.cacheKey)-\(age.months)"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        Celebrations.shared.celebrate(
            age.months % 12 == 0 ? tr("Happy birthday, \(baby.displayName)!", "عيد ميلاد سعيد يا \(baby.displayName)!")
                                 : tr("\(baby.displayName) is \(Count.months(age.months)) today", "عمر \(baby.displayName) اليوم \(Count.months(age.months))"),
            subtitle: tr("Take this month's photo and make the month card.", "التقط صورة هذا الشهر واصنع بطاقة الشهر."),
            icon: .birthday, big: true, delay: 0.8)
    }

    // MARK: Tip of the day

    private var tipOfTheDay: some View {
        let tip = DailyTips.tip(for: age)
        return HStack(alignment: .top, spacing: 14) {
            IconBlob(icon: tip.icon, tint: Palette.sky, size: 46)
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: tr("Today's note", "ملاحظة اليوم"), tint: Palette.sky)
                Text(tip.text.text)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(padding: 18)
    }

    // MARK: Hero

    private var photoBinding: Binding<Data?> {
        Binding(get: { baby.photo }, set: { newValue in
            baby.photo = newValue
            Persistence.shared.save()
            WidgetBridge.update(baby: baby, isPremium: store.isPremium)
        })
    }

    private var hero: some View {
        let headline = age.headline
        return ZStack(alignment: .bottomLeading) {
            if let image = ImageTools.thumbnail(for: baby.photo, key: baby.cacheKey, maxSide: 1000) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 340)
                    .clipped()
                    .stretchyHeader()
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
            } else {
                LinearGradient(colors: [Palette.claySoft, Palette.butterSoft], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .frame(height: 300)
                VStack {
                    PhotoPickerButton(data: photoBinding) {
                        Label(tr("Add \(baby.displayName)'s photo", "أضف صورة \(baby.displayName)"), systemImage: "camera")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.clay)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(Palette.surface, in: Capsule())
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 70)
            }

            let hasPhoto = baby.photo != nil
            VStack(alignment: .leading, spacing: 4) {
                Text(baby.displayName)
                    .font(.serifSize(38))
                    .foregroundStyle(hasPhoto ? .white : Palette.ink)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(headline.value).font(.serifSize(24))
                        .contentTransition(.numericText())
                    Text(headline.unit).font(.headline)
                    if let detail = headline.detail {
                        Text("· \(detail)").font(.headline).opacity(0.85)
                    }
                }
                .foregroundStyle(hasPhoto ? .white : Palette.ink)
                if age.usesCorrectedAge {
                    Text(tr("Corrected age: \(age.correctedText)", "العمر المصحّح: \(age.correctedText)"))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(hasPhoto ? .white.opacity(0.85) : Palette.sage)
                }
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 8) {
                Text(tr("Day \(age.days + 1)", "اليوم \(age.days + 1)"))
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                if baby.photo != nil {
                    PhotoPickerButton(data: photoBinding) {
                        Image(systemName: "camera")
                            .font(.footnote.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .accessibilityLabel(tr("Change photo", "تغيير الصورة"))
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(14)
        }
        .shadow(color: .black.opacity(0.06), radius: 18, y: 8)
    }

    // MARK: This week

    private var thisWeek: some View {
        VStack(alignment: .leading, spacing: 14) {
            Eyebrow(text: WeeklyGuide.periodLabel(for: age), tint: Palette.clay)
            Text(guide.title.text)
                .font(.serif(.title))
                .foregroundStyle(Palette.ink)
            Text(guide.body.text)
                .font(.body)
                .foregroundStyle(Palette.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 10) {
                Text(tr("You might notice", "قد تلاحظ"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
                ForEach(guide.notice, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Circle().fill(Palette.sage).frame(width: 6, height: 6)
                        Text(item.text).font(.subheadline).foregroundStyle(Palette.ink)
                    }
                }
            }
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb").foregroundStyle(Palette.butter)
                Text(guide.tip.text).font(.subheadline).foregroundStyle(Palette.ink)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.butterSoft, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
        }
        .card(padding: 20)
    }

    // MARK: Milestones

    private var checkpoint: Int { Milestones.currentCheckpoint(devMonths: age.developmentalMonths) }

    private var milestonesCard: some View {
        let items = Milestones.items(at: checkpoint)
        let done = items.filter { baby.answer(for: $0.id) == .yes }.count
        let open = items.filter { baby.answer(for: $0.id) == .unanswered }.prefix(3)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ZStack {
                    ProgressRing(progress: items.isEmpty ? 0 : Double(done) / Double(items.count), lineWidth: 5, tint: Palette.sage)
                    RollingNumber(value: done, font: .headline)
                }
                .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Milestones by \(Milestones.label(checkpoint))", "مهارات حتى \(Milestones.label(checkpoint))"))
                        .font(.serif(.title3))
                        .foregroundStyle(Palette.ink)
                    Text(tr("\(done) of \(items.count) seen · most babies do these by this age", "\(done) من \(items.count) · يتقنها معظم الأطفال بهذا العمر"))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            if open.isEmpty {
                Text(tr("You've answered everything for this age. Lovely work.", "أجبت عن كل مهارات هذا العمر. عمل رائع."))
                    .font(.subheadline)
                    .foregroundStyle(Palette.sage)
            } else {
                ForEach(Array(open)) { m in
                    MilestoneRow(baby: baby, milestone: m, compact: true)
                }
            }
            Button { state.selectedTab = .grow } label: {
                HStack {
                    Text(tr("See all milestones", "عرض كل المهارات"))
                    Image(systemName: L10n.isArabic ? "arrow.left" : "arrow.right")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.clay)
            }
        }
        .card(padding: 20)
    }

    // MARK: Firsts

    private var dismissedPrompts: Set<String> { Set(dismissedPromptsRaw.split(separator: ",").map(String.init)) }

    @ViewBuilder
    private var firstPrompt: some View {
        let saved = Set(baby.firstList.compactMap(\.kind)).union(dismissedPrompts)
        if let next = FirstsCatalog.nextPrompt(ageMonths: age.developmentalMonths, saved: saved) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    IconBlob(icon: next.icon, tint: Palette.clay, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Eyebrow(text: tr("Firsts book", "كتاب الأوائل"))
                        Text(next.prompt.text)
                            .font(.serif(.title3))
                            .foregroundStyle(Palette.ink)
                    }
                }
                HStack(spacing: 10) {
                    Button(tr("Yes! Save it", "نعم! احفظها")) { editingFirst = next }
                        .buttonStyle(PrimaryButtonStyle())
                    Button(tr("Not yet", "ليس بعد")) {
                        withAnimation { dismissedPromptsRaw = (dismissedPrompts.union([next.id])).joined(separator: ",") }
                    }
                    .buttonStyle(SoftButtonStyle())
                    .frame(maxWidth: 130)
                }
            }
            .card(padding: 20, fill: Palette.claySoft.opacity(0.55))
        }
    }

    // MARK: Is this normal now

    private var normalNow: some View {
        let articles = NormalGuide.relevant(to: age.developmentalMonths, limit: 5)
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("Is this normal?", "هل هذا طبيعي؟"),
                          subtitle: tr("What parents ask most at this age", "أكثر ما يسأله الأهل في هذا العمر"),
                          actionTitle: tr("All", "الكل")) { state.selectedTab = .guide }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(articles) { a in
                        Button { article = a } label: {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    BMIconView(icon: a.topic.icon, size: 22, color: a.verdict.tint)
                                    Spacer()
                                    VerdictBadge(verdict: a.verdict)
                                }
                                Text(a.question.text)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Palette.ink)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(4)
                                Spacer(minLength: 0)
                            }
                            .padding(16)
                            .frame(width: 220, height: 150, alignment: .topLeading)
                            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
                        }
                        .buttonStyle(.pressable)
                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content
                                .scaleEffect(phase.isIdentity ? 1 : 0.92)
                                .rotation3DEffect(.degrees(phase.value * -8), axis: (x: 0, y: 1, z: 0))
                                .opacity(phase.isIdentity ? 1 : 0.7)
                        }
                    }
                }
                .padding(.horizontal, 2)
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            Button { showEmergency = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "cross.case.fill").foregroundStyle(Palette.alert)
                    Text(tr("When to get help right away", "متى تطلب المساعدة فورًا"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.alert)
                    Spacer()
                    Image(systemName: L10n.isArabic ? "chevron.left" : "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Palette.alert)
                }
                .padding(14)
                .background(Palette.alertSoft, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Countdown

    private var countdown: some View {
        let next = age.nextMonthBirthday
        let isToday = age.isMonthBirthday
        return HStack(spacing: 16) {
            VStack(spacing: 0) {
                Text(isToday ? "\(age.months)" : "\(next.daysLeft)")
                    .font(.serifSize(34))
                    .foregroundStyle(Palette.clay)
                Text(isToday ? tr("months", "أشهر") : tr("days", "أيام"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
            }
            .frame(width: 70)
            VStack(alignment: .leading, spacing: 6) {
                Text(isToday
                     ? tr("Happy \(Count.months(age.months)), \(baby.displayName)!", "عمر \(baby.displayName) اليوم \(Count.months(age.months))! 🎉")
                     : tr("Until \(baby.displayName) turns \(Count.months(next.months))", "حتى يكتمل لـ\(baby.displayName) \(Count.months(next.months))"))
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                Button(isToday ? tr("Make the month card", "اصنع بطاقة الشهر") : tr("Preview the month card", "معاينة بطاقة الشهر")) {
                    showMonthCard = true
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.clay)
            }
            Spacer(minLength: 0)
        }
        .card(padding: 18)
    }

    // MARK: Try today

    @ViewBuilder
    private var tryToday: some View {
        let options = Milestones.activities(near: age.developmentalMonths)
        if !options.isEmpty {
            let activity = options[age.days % options.count]
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: tr("Try today", "جرّب اليوم"), tint: Palette.sage)
                Text(activity.title.text)
                    .font(.serif(.title3))
                    .foregroundStyle(Palette.ink)
                Text(activity.how.text)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .card(padding: 20, fill: Palette.sageSoft.opacity(0.7))
        }
    }

    private var disclaimer: some View {
        Text(tr("BabyMeter offers general information based on CDC, AAP and WHO guidance. It is not a diagnosis. Trust your instincts and talk to your baby's doctor about any concern.",
                "يقدّم بيبي ميتر معلومات عامة مبنية على إرشادات CDC وAAP ومنظمة الصحة العالمية، وليس تشخيصًا. ثق بإحساسك وتحدّث مع طبيب طفلك عن أي قلق."))
            .font(.caption)
            .foregroundStyle(Palette.inkFaint)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
    }
}
