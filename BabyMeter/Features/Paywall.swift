import SwiftUI

/// The paywall is honest and closable: it shows exactly what Plus adds, a clear trial
/// timeline, and never hides safety information behind payment.
struct PaywallView: View {
    let reason: PaywallReason
    var babyName: String? = nil
    var photo: Data? = nil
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
                    benefits.reveal(1)
                    plans.reveal(2)
                    if let days = store.trialDays(plan) { trialTimeline(days: days) }
                    cta
                    footer
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.top, 56)
                .padding(.bottom, 30)
                .readableWidth()
            }
            closeButton
        }
        .task {
            if store.packages.isEmpty { await store.loadOfferings() }
            if store.packages[.annual] == nil, let first = PlanKind.allCases.first(where: { store.packages[$0] != nil }) { plan = first }
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation(.easeIn(duration: 0.4)) { showClose = true }
        }
        .sensoryFeedback(.success, trigger: celebrate)
        .interactiveDismissDisabled(reason == .onboarding)
    }

    // MARK: Sections

    private var hero: some View {
        VStack(spacing: 16) {
            if photo != nil || babyName != nil {
                BabyPhoto(data: photo, name: name, key: "paywall", size: 112)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 4))
                    .shadow(color: Palette.clay.opacity(0.25), radius: 20, y: 8)
            } else {
                HeartbeatMark().frame(width: 130, height: 130)
            }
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
        default: return tr("A calm, clear guide to \(name)'s first years", "دليل هادئ وواضح لسنوات \(name) الأولى")
        }
    }

    private var subheadline: String {
        switch reason {
        case .sharing: return tr("Invite your partner. One plan covers you both.", "ادعُ شريكك. اشتراك واحد يكفيكما معًا.")
        case .guide: return tr("Every answer, every age — without the 3 a.m. searching.", "كل الإجابات لكل الأعمار — بلا بحث في الثالثة فجرًا.")
        case .growth: return tr("See exactly where \(name) sits on the WHO curves.", "اعرف موقع \(name) بدقة على منحنيات منظمة الصحة العالمية.")
        case .poster: return tr("Every poster style, print-ready and without the BabyMeter line.", "كل أشكال البوستر، جاهزة للطباعة وبدون سطر BabyMeter.")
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
            ForEach(PlanKind.allCases) { kind in
                if store.packages[kind] != nil { planCard(kind) }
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
                                .foregroundStyle(.white)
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
                    .foregroundStyle(.white)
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
                        celebrate.toggle()
                        close()
                    }
                }
            } label: {
                if store.isPurchasing {
                    ProgressView().tint(.white)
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
