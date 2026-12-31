import SwiftUI

import CoreData

// MARK: - Entry point (A/B)

/// Shows paywall A or B for this install (see `PaywallExperiment`). Both are honest and closable,
/// and neither hides safety information behind payment.
struct PaywallView: View {
    let reason: PaywallReason
    var babyName: String? = nil
    var photo: Data? = nil
    var onFinish: (() -> Void)? = nil

    @Environment(PlusStore.self) private var store
    @Environment(AppState.self) private var state
    @FetchRequest(sortDescriptors: [NSSortDescriptor(key: "createdAt", ascending: true)])
    private var babies: FetchedResults<Baby>
    @State private var ready = false

    private var activeBaby: Baby? {
        babies.first { $0.objectID.uriRepresentation().absoluteString == state.selectedBabyURI } ?? babies.first
    }

    /// B needs its own product; until it's available everyone sees A.
    private var shown: PaywallVariant {
        if let forced = ScreenshotMode.paywall { return forced }
        return PaywallExperiment.variant == .simple && store.liteProduct != nil ? .simple : .keepsake
    }

    var body: some View {
        Group {
            if !ready && ScreenshotMode.paywall == nil && PaywallExperiment.variant == .simple && store.liteProduct == nil {
                ZStack { BreathingBackground(); ProgressView() }
            } else if shown == .simple {
                SimplePaywall(reason: reason, babyName: babyName ?? activeBaby?.displayName, onFinish: onFinish)
            } else {
                KeepsakePaywall(reason: reason, babyName: babyName ?? activeBaby?.displayName,
                                photo: photo ?? activeBaby?.photo, baby: activeBaby, onFinish: onFinish)
            }
        }
        .task {
            if store.packages.isEmpty || store.liteProduct == nil { await store.loadOfferings() }
            ready = true
            PaywallExperiment.recordShown(shown, reason: reason.rawValue)
        }
        .interactiveDismissDisabled(reason == .onboarding)
    }
}

// MARK: - A · Keepsake

/// Personal and emotional: the baby's own photos, a clear trial timeline, yearly plan first.
struct KeepsakePaywall: View {
    let reason: PaywallReason
    var babyName: String? = nil
    var photo: Data? = nil
    var baby: Baby? = nil
    var onFinish: (() -> Void)? = nil

    @Environment(PlusStore.self) private var store
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var plan: PlanKind = .annual
    @State private var showClose = false
    @State private var celebrate = false

    private var name: String { babyName ?? tr("your baby", "طفلك") }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            BreathingBackground()
            ScrollView {
                VStack(spacing: 24) {
                    hero.reveal(0)
                    // Price and action first, so they're visible without scrolling.
                    plans.reveal(1)
                    if let days = store.trialDays(plan) { trialTimeline(days: days) }
                    cta
                    benefits.reveal(2)
                    footer
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.top, 56)
                .padding(.bottom, 30)
                .readableWidth()
            }
            .defaultScrollAnchor(ScreenshotMode.scrollToEnd ? .bottom : .top)
            closeButton
        }
        .task {
            if store.packages.isEmpty { await store.loadOfferings() }
            if store.packages[.annual] == nil, let first = [PlanKind.annual, .monthly].first(where: { store.packages[$0] != nil }) { plan = first }
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation(.easeIn(duration: 0.4)) { showClose = true }
        }
        .sensoryFeedback(.success, trigger: celebrate)
    }

    // MARK: Sections

    /// Up to three of the baby's own photos (newest memories first, then the profile photo).
    private var keepsakePhotos: [UIImage] {
        var data = ScreenshotMode.photos.isEmpty ? Array((baby?.allPhotos.map { $0.data } ?? []).prefix(2)) : Array(ScreenshotMode.photos.prefix(2))
        if let photo { data.append(photo) } else if ScreenshotMode.photos.count > 2 { data.append(ScreenshotMode.photos[2]) }
        return data.prefix(3).compactMap { ImageTools.downscaled($0, maxSide: 500).map { UIImage(cgImage: $0) } }
    }

    @ViewBuilder
    private var photoFan: some View {
        let photos = keepsakePhotos
        if photos.count >= 2 {
            ZStack {
                ForEach(Array(photos.enumerated()), id: \.offset) { i, image in
                    let angle: Double = photos.count == 2 ? (i == 0 ? -7 : 7) : [-10, 10, 0][i]
                    let x: CGFloat = photos.count == 2 ? (i == 0 ? -44 : 44) : [-70, 70, 0][i]
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: i == photos.count - 1 ? 128 : 108, height: i == photos.count - 1 ? 160 : 136)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white, lineWidth: 4))
                        .shadow(color: Palette.ink.opacity(0.18), radius: 14, y: 8)
                        .rotationEffect(.degrees(angle))
                        .offset(x: x, y: i == photos.count - 1 ? 0 : 10)
                }
            }
            .frame(height: 176)
        } else if photo != nil || babyName != nil {
            BabyPhoto(data: photo, name: name, key: "paywall", size: 112)
                .overlay(Circle().strokeBorder(.white, lineWidth: 4))
                .shadow(color: Palette.clay.opacity(0.25), radius: 20, y: 8)
        } else {
            HeartbeatMark().frame(width: 130, height: 130)
        }
    }

    private var hero: some View {
        VStack(spacing: 16) {
            photoFan
            Eyebrow(text: tr("BabyMeter Plus", "بيبي ميتر بلس"), tint: Palette.clay)
            Text(headline)
                .font(.serifSize(30))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(subheadline)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.inkSoft)
        }
    }

    private var headline: String {
        switch reason {
        case .sharing: return tr("Raise \(name) together", "ربّوا \(name) معًا")
        case .widget: return tr("\(name), on your Home Screen", "\(name) على شاشتك الرئيسية")
        case .cards: return tr("Every month, beautifully kept", "كل شهر… محفوظ بجمال")
        case .poster: return tr("\(name)'s firsts, on your wall", "أوائل \(name)… على حائطك")
        case .film: return tr("\(name)'s first year, as a film", "سنة \(name) الأولى… في فيلم")
        case .foods: return tr("Every new taste, remembered", "كل طعم جديد… محفوظ")
        case .visitReport: return tr("Walk into every check-up prepared", "ادخل كل زيارة للطبيب وأنت مستعد")
        case .memories: return tr("\(name)'s firsts deserve more than a camera roll", "أوائل \(name) تستحق أكثر من ألبوم الصور")
        default: return tr("Keep all of \(name)'s first years", "احفظ سنوات \(name) الأولى كاملة")
        }
    }

    private var subheadline: String {
        switch reason {
        case .sharing: return tr("Invite your partner. One plan covers you both.", "ادعُ شريكك. اشتراك واحد يكفيكما معًا.")
        case .guide: return tr("Every answer, every age — without the 3 a.m. searching.", "كل الإجابات لكل الأعمار — بلا بحث في الثالثة فجرًا.")
        case .growth: return tr("See exactly where \(name) sits on the WHO curves.", "اعرف موقع \(name) بدقة على منحنيات منظمة الصحة العالمية.")
        case .poster: return tr("Every poster style, print-ready and without the BabyMeter line.", "كل أشكال البوستر، جاهزة للطباعة وبدون سطر BabyMeter.")
        case .film: return tr("Four templates, original music, your own words. Save it and share it as often as you like.", "أربعة قوالب وموسيقى أصلية وكلماتكم أنتم. احفظه وشاركه متى شئت.")
        case .foods: return tr("Save every food \(name) tries, shared with the family and ready for the doctor.", "سجّل كل طعام يجرّبه \(name)، مشتركًا مع العائلة وجاهزًا للطبيب.")
        case .visitReport: return tr("A one-page report for the pediatrician: growth, skills, sick days and your questions.", "تقرير من صفحة واحدة لطبيب الأطفال: النمو والمهارات وأيام المرض وأسئلتك.")
        default: return tr("Know what's normal, catch what matters early, and keep every first.", "اعرف الطبيعي، والتقط المهم مبكرًا، واحفظ كل «أول مرة».")
        }
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 16) {
            benefitRow(.guide, Palette.clay,
                       tr("Every \"is this normal?\" answer", "كل إجابات «هل هذا طبيعي؟»"),
                       tr("46 calm answers built on AAP, CDC & WHO advice", "46 إجابة هادئة مبنية على إرشادات AAP وCDC ومنظمة الصحة العالمية"))
            benefitRow(.growth, Palette.sage,
                       tr("All milestones + doctor notes", "كل المهارات + ملاحظات للطبيب"),
                       tr("CDC checklists to age 3, ready to share at checkups", "قوائم CDC حتى 3 سنوات، جاهزة للمشاركة في الفحوصات"))
            benefitRow(.development, Palette.sky,
                       tr("WHO growth percentiles", "مئينات النمو من منظمة الصحة العالمية"),
                       tr("Weight, length and head, plotted on real curves", "الوزن والطول ومحيط الرأس على منحنيات حقيقية"))
            benefitRow(.social, Palette.butter,
                       tr("Share with your partner", "المشاركة مع الشريك"),
                       tr("Both parents, one timeline, synced through iCloud", "الوالدان، يوميات واحدة، مزامنة عبر iCloud"))
            benefitRow(.memories, Palette.clay,
                       tr("Unlimited memories & photo widget", "ذكريات بلا حدود وويدجت الصور"),
                       tr("Month cards in every style, without watermark", "بطاقات الأشهر بكل التصاميم وبدون علامة مائية"))
        }
        .card(padding: 20)
    }

    private func benefitRow(_ icon: BMIcon, _ tint: Color, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            IconBlob(icon: icon, tint: tint, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                Text(detail).font(.footnote).foregroundStyle(Palette.inkSoft)
            }
        }
    }

    private var plans: some View {
        VStack(spacing: 10) {
            if store.packages.isEmpty {
                HStack(spacing: 10) {
                    if store.isLoading { ProgressView() }
                    Text(store.isLoading ? tr("Loading plans…", "جارٍ تحميل الخطط…")
                                         : (store.errorMessage ?? tr("Plans are unavailable right now.", "الخطط غير متاحة الآن.")))
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSoft)
                }
                .card()
            }
            HStack(spacing: 10) {
                ForEach([PlanKind.annual, .monthly]) { kind in
                    if store.hasPlan(kind) { planTile(kind) }
                }
            }
        }
    }

    private func planCard(_ kind: PlanKind) -> some View {
        let selected = plan == kind
        return Button { withAnimation(.snappy) { plan = kind } } label: {
            HStack(spacing: 14) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Palette.clay : Palette.hairline)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(kind.title).font(.headline).foregroundStyle(Palette.ink)
                        if kind == .annual {
                            Text(tr("Most popular", "الأكثر اختيارًا"))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Palette.onAccent)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Palette.clay, in: Capsule())
                        }
                    }
                    Text(planDetail(kind)).font(.footnote).foregroundStyle(Palette.inkSoft)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(store.price(kind) ?? "").font(.headline).foregroundStyle(Palette.ink)
                    Text(kind == .lifetime ? tr("once", "مرة واحدة") : (kind == .annual ? tr("/ year", "/ سنة") : tr("/ month", "/ شهر")))
                        .font(.caption).foregroundStyle(Palette.inkFaint)
                }
            }
            .padding(16)
            .background(selected ? Palette.claySoft.opacity(0.6) : Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(selected ? Palette.clay : Palette.hairline, lineWidth: selected ? 1.5 : 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func planTile(_ kind: PlanKind) -> some View {
        let selected = plan == kind
        return Button { Haptics.tap(); withAnimation(Motion.snappy) { plan = kind } } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(kind.title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.inkSoft)
                Text(store.price(kind) ?? "—").font(.serifSize(24)).foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(kind == .annual ? (store.annualPerMonth.map { tr("\($0) a month", "\($0) شهريًا") } ?? tr("per year", "سنويًا"))
                                     : tr("per month", "شهريًا"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(kind == .annual ? Palette.sage : Palette.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.top, 18).padding(.bottom, 14)
            .background(selected ? Palette.claySoft.opacity(0.55) : Palette.surface,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(selected ? Palette.clay : Palette.hairline, lineWidth: selected ? 2 : 0.5))
            .overlay(alignment: .topLeading) {
                if kind == .annual {
                    Text(store.trialDays(.annual).map { tr("\($0) days free", "\($0) أيام مجانًا") }
                         ?? store.annualSavings.map { tr("Save \($0)%", "وفّر \($0)%") } ?? tr("Best value", "الأوفر"))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Palette.onAccent)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Palette.clay, in: Capsule())
                        .offset(x: 12, y: -10)
                }
            }
            .shadow(color: selected ? Palette.clay.opacity(0.18) : .clear, radius: 12, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func planDetail(_ kind: PlanKind) -> String {
        switch kind {
        case .annual:
            var parts: [String] = []
            if let days = store.trialDays(.annual) { parts.append(tr("\(days) days free", "\(days) أيام مجانًا")) }
            if let perMonth = store.annualPerMonth { parts.append(tr("\(perMonth) / month", "\(perMonth) / شهر")) }
            if let save = store.annualSavings { parts.append(tr("save \(save)%", "وفّر \(save)%")) }
            return parts.joined(separator: " · ")
        case .monthly:
            return tr("Flexible, cancel anytime", "مرن، ألغِ في أي وقت")
        case .lifetime:
            return tr("Pay once, keep forever", "ادفع مرة واحدة واحتفظ به للأبد")
        }
    }

    private func trialTimeline(days: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            timelineRow("lock.open", tr("Today", "اليوم"), tr("Full access to everything in Plus", "وصول كامل لكل ميزات بلس"), last: false)
            timelineRow("bell", tr("Day \(max(1, days - 2))", "اليوم \(max(1, days - 2))"), tr("We'll remind you before the trial ends", "سنذكّرك قبل انتهاء التجربة"), last: false)
            timelineRow("star", tr("Day \(days)", "اليوم \(days)"), tr("Your plan starts — cancel anytime before", "تبدأ خطتك — يمكنك الإلغاء قبلها في أي وقت"), last: true)
        }
        .card(padding: 18)
    }

    private func timelineRow(_ symbol: String, _ title: String, _ detail: String, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Image(systemName: symbol)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Palette.onAccent)
                    .frame(width: 30, height: 30)
                    .background(Palette.clay, in: Circle())
                if !last {
                    Rectangle().fill(Palette.claySoft).frame(width: 2, height: 26)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                Text(detail).font(.footnote).foregroundStyle(Palette.inkSoft)
            }
            .padding(.top, 5)
        }
    }

    private var cta: some View {
        VStack(spacing: 10) {
            Button {
                Task {
                    if await store.purchase(plan) {
                        PaywallExperiment.recordPurchase(.keepsake, product: plan.productID)
                        celebrate.toggle()
                        close()
                    }
                }
            } label: {
                if store.isPurchasing {
                    ProgressView().tint(Palette.onAccent)
                } else {
                    Text(ctaTitle)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(store.packages[plan] == nil || store.isPurchasing)

            Text(ctaFootnote)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.inkSoft)

            if let error = store.errorMessage, !store.packages.isEmpty {
                Text(error).font(.footnote).foregroundStyle(Palette.alert).multilineTextAlignment(.center)
            }
        }
    }

    private var ctaTitle: String {
        if let days = store.trialDays(plan) { return tr("Start my \(days)-day free trial", "ابدأ تجربتي المجانية لـ\(days) أيام") }
        if plan == .lifetime { return tr("Get lifetime access", "احصل على وصول مدى الحياة") }
        return tr("Continue", "متابعة")
    }

    private var ctaFootnote: String {
        if let days = store.trialDays(plan), let price = store.price(plan) {
            return tr("Free for \(days) days, then \(price) per year. Cancel anytime in Settings.",
                      "مجاني لمدة \(days) أيام، ثم \(price) سنويًا. يمكنك الإلغاء في أي وقت من الإعدادات.")
        }
        switch plan {
        case .lifetime: return tr("One payment. No subscription.", "دفعة واحدة. بلا اشتراك.")
        case .monthly: return tr("Renews monthly until cancelled.", "يتجدد شهريًا حتى الإلغاء.")
        case .annual: return tr("Renews yearly until cancelled.", "يتجدد سنويًا حتى الإلغاء.")
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "cross.case").foregroundStyle(Palette.sage)
                Text(tr("Built on CDC, AAP and WHO guidance. Safety signs are always free.", "مبني على إرشادات CDC وAAP ومنظمة الصحة العالمية. علامات الخطر مجانية دائمًا."))
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
            }
            HStack(spacing: 18) {
                Button(tr("Restore", "استعادة")) {
                    Task { if await store.restore() { close() } }
                }
                Button(tr("Terms", "الشروط")) { openURL(AppConfig.termsURL) }
                Button(tr("Privacy", "الخصوصية")) { openURL(AppConfig.privacyURL) }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Palette.inkSoft)
        }
    }

    private var closeButton: some View {
        Button { close() } label: {
            if reason == .onboarding {
                Text(tr("Not now", "ليس الآن"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
            } else {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Palette.inkSoft)
                    .frame(width: 34, height: 34)
                    .background(.ultraThinMaterial, in: Circle())
            }
        }
        .padding(.trailing, 18)
        .padding(.top, 10)
        .opacity(showClose ? 1 : 0)
        .accessibilityLabel(tr("Close", "إغلاق"))
    }

    private func close() {
        if let onFinish { onFinish() } else { dismiss() }
    }
}

// MARK: - B · Simple

/// Plain and practical: what's free, what Plus adds, one lower yearly price, no trial.
struct SimplePaywall: View {
    let reason: PaywallReason
    var babyName: String? = nil
    var onFinish: (() -> Void)? = nil

    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var showClose = false
    @State private var celebrate = false

    private var name: String { babyName ?? tr("your baby", "طفلك") }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            PaperBackground()
            ScrollView {
                VStack(spacing: 22) {
                    header.reveal(0)
                    table.reveal(1)
                    priceBlock.reveal(2)
                    footer
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.top, 60)
                .padding(.bottom, 30)
                .readableWidth()
            }
            .defaultScrollAnchor(ScreenshotMode.scrollToEnd ? .bottom : .top)
            closeButton
        }
        .task {
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.easeIn(duration: 0.3)) { showClose = true }
        }
        .sensoryFeedback(.success, trigger: celebrate)
    }

    private var header: some View {
        VStack(spacing: 10) {
            Text("PLUS")
                .font(.caption.weight(.heavy))
                .tracking(3)
                .foregroundStyle(Palette.onAccent)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(Palette.ink, in: Capsule())
            Text(tr("Everything for \(name).\nOne small price.", "كل شيء لـ\(name).\nبسعر بسيط."))
                .font(.serifSize(32))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let perMonth = store.litePerMonth {
                Text(tr("Less than \(perMonth) a month.", "أقل من \(perMonth) شهريًا."))
                    .font(.body.weight(.medium))
                    .foregroundStyle(Palette.inkSoft)
            }
        }
    }

    private struct Row: Identifiable {
        var id: String { title }
        let title: String
        let free: String?
        let plus: String
    }

    private var rows: [Row] {
        [
            Row(title: tr("Daily basics & safety signs", "الأساسيات اليومية وعلامات الخطر"), free: "✓", plus: "✓"),
            Row(title: tr("Milestones", "المهارات"), free: tr("Up to now", "حتى الآن"), plus: tr("All ages + notes", "كل الأعمار + ملاحظات")),
            Row(title: tr("\"Is this normal?\" answers", "إجابات «هل هذا طبيعي؟»"), free: tr("Essentials", "الأساسية"), plus: tr("All 46", "كلها")),
            Row(title: tr("WHO growth percentiles", "مئينات النمو"), free: nil, plus: "✓"),
            Row(title: tr("Photos on memories", "صور على الذكريات"), free: tr("5", "5"), plus: tr("Unlimited", "بلا حدود")),
            Row(title: tr("Foods tried (guide is free)", "الأطعمة المجرّبة (الدليل مجاني)"), free: "\(FoodLog.freeFoods)", plus: tr("Unlimited", "بلا حدود")),
            Row(title: tr("Posters", "البوستر"), free: tr("1 style", "شكل واحد"), plus: tr("All, no line", "الكل، بلا علامة")),
            Row(title: tr("Share with your partner", "المشاركة مع الشريك"), free: nil, plus: "✓"),
            Row(title: tr("Photo widget", "ويدجت الصور"), free: nil, plus: "✓"),
        ]
    }

    private var table: some View {
        VStack(spacing: 0) {
            HStack {
                Text("").frame(maxWidth: .infinity, alignment: .leading)
                Text(tr("Free", "مجاني")).frame(width: 72)
                Text("Plus").frame(width: 84)
                    .foregroundStyle(Palette.clay)
            }
            .font(.footnote.weight(.bold))
            .foregroundStyle(Palette.inkSoft)
            .padding(.horizontal, 16).padding(.vertical, 12)
            ForEach(rows) { row in
                Divider().overlay(Palette.hairline)
                HStack(spacing: 8) {
                    Text(row.title)
                        .font(.subheadline)
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    cell(row.free, plus: false).frame(width: 72)
                    cell(row.plus, plus: true).frame(width: 84)
                }
                .padding(.horizontal, 16).padding(.vertical, 11)
            }
        }
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
        .overlay(alignment: .trailing) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Palette.claySoft.opacity(0.45))
                .frame(width: 92)
                .padding(.vertical, 4)
                .padding(.trailing, 4)
                .allowsHitTesting(false)
                .blendMode(.multiply)
        }
        .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
    }

    @ViewBuilder
    private func cell(_ value: String?, plus: Bool) -> some View {
        if value == "✓" {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(plus ? Palette.clay : Palette.sage)
        } else if let value {
            Text(value).font(.caption.weight(.semibold)).foregroundStyle(plus ? Palette.clay : Palette.inkSoft)
                .multilineTextAlignment(.center)
        } else {
            Image(systemName: "minus").foregroundStyle(Palette.inkFaint)
        }
    }

    private var priceBlock: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    if await store.purchaseLite() {
                        PaywallExperiment.recordPurchase(.simple, product: PlusStore.liteProductID)
                        celebrate.toggle()
                        close()
                    }
                }
            } label: {
                if store.isPurchasing {
                    ProgressView().tint(Palette.onAccent)
                } else {
                    Text(tr("Get Plus · \(store.litePrice ?? "") a year", "احصل على بلس · \(store.litePrice ?? "") سنويًا"))
                }
            }
            .buttonStyle(PrimaryButtonStyle(tint: Palette.ink))
            .disabled(store.litePrice == nil || store.isPurchasing)

            Text(tr("Billed once a year. Renews until cancelled. Cancel anytime in Settings.",
                    "يُدفع مرة في السنة، ويتجدد حتى الإلغاء. ألغِ متى شئت من الإعدادات."))
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.inkSoft)

            if store.hasPlan(.monthly), let monthly = store.price(.monthly) {
                Button {
                    Task {
                        if await store.purchase(.monthly) {
                            PaywallExperiment.recordPurchase(.simple, product: PlanKind.monthly.productID)
                            celebrate.toggle()
                            close()
                        }
                    }
                } label: {
                    Text(tr("Prefer monthly? \(monthly) a month", "تفضّل الشهري؟ \(monthly) شهريًا"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.clay)
                }
                .disabled(store.isPurchasing)
            }

            if let error = store.errorMessage {
                Text(error).font(.footnote).foregroundStyle(Palette.alert).multilineTextAlignment(.center)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Text(tr("Made by a pediatrician · Built on AAP, CDC & WHO guidance", "من طبيب أطفال · وفق إرشادات AAP وCDC ومنظمة الصحة العالمية"))
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
            HStack(spacing: 18) {
                Button(tr("Restore", "استعادة")) { Task { if await store.restore() { close() } } }
                Button(tr("Terms", "الشروط")) { openURL(AppConfig.termsURL) }
                Button(tr("Privacy", "الخصوصية")) { openURL(AppConfig.privacyURL) }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Palette.inkSoft)
        }
    }

    private var closeButton: some View {
        Button { close() } label: {
            if reason == .onboarding {
                Text(tr("Not now", "ليس الآن"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
            } else {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Palette.inkSoft)
                    .frame(width: 34, height: 34)
                    .background(.ultraThinMaterial, in: Circle())
            }
        }
        .padding(.trailing, 18)
        .padding(.top, 10)
        .opacity(showClose ? 1 : 0)
        .accessibilityLabel(tr("Close", "إغلاق"))
    }

    private func close() {
        if let onFinish { onFinish() } else { dismiss() }
    }
}

// MARK: - Presenting the paywall from anywhere (including other sheets)

struct PaywallHost: ViewModifier {
    @Environment(AppState.self) private var state

    func body(content: Content) -> some View {
        @Bindable var state = state
        content.sheet(item: $state.paywallReason) { reason in
            PaywallView(reason: reason)
        }
    }
}

extension View {
    func paywallHost() -> some View { modifier(PaywallHost()) }
}
