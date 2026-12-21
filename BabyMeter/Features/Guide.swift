import SwiftUI

/// "Is this normal?" — a calm, searchable library organised the way worries arrive.
struct GuideView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @State private var query = ""

    private var months: Double { baby.age.developmentalMonths }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if query.isEmpty {
                        intro.reveal(0)
                        emergencyLink.reveal(1)
                        section(title: tr("For \(baby.displayName)'s age", "لعمر \(baby.displayName)"),
                                articles: NormalGuide.relevant(to: months, limit: 6))
                            .reveal(2)
                        ForEach(Array(GuideTopic.allCases.enumerated()), id: \.element) { index, topic in
                            let items = NormalGuide.articles.filter { $0.topic == topic }
                            if !items.isEmpty {
                                section(title: topic.title.text, icon: topic.icon, articles: items)
                                    .reveal(3 + index)
                                    .scrollDepth()
                            }
                        }
                        NavigationLink { SourcesView() } label: {
                            Label(tr("Based on CDC, AAP and WHO guidance. See the sources", "مبني على إرشادات CDC وAAP ومنظمة الصحة العالمية. اطّلع على المصادر"),
                                  systemImage: "cross.case")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Palette.inkSoft)
                        }
                        .padding(.top, 4)
                    } else {
                        let results = NormalGuide.search(query)
                        if results.isEmpty {
                            ContentUnavailableView(tr("No answer yet", "لا توجد إجابة بعد"),
                                                   systemImage: "magnifyingglass",
                                                   description: Text(tr("Try another word. If you're worried, call your baby's doctor — that's always the right call.",
                                                                        "جرّب كلمة أخرى. وإن كنت قلقًا، اتصل بطبيب طفلك — هذا دائمًا القرار الصحيح.")))
                        } else {
                            section(title: tr("Results", "النتائج"), articles: results)
                        }
                    }
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.bottom, 30)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(tr("Is this normal?", "هل هذا طبيعي؟"))
            .searchable(text: $query, prompt: tr("Hiccups, green poop, fever…", "حازوقة، براز أخضر، حرارة…"))
            .navigationDestination(for: String.self) { id in
                if id == "emergency" {
                    EmergencyView()
                } else if let article = NormalGuide.article(id: id) {
                    ArticleView(article: article)
                }
            }
        }
    }

    private var intro: some View {
        Text(tr("Calm answers to the questions that keep new parents up at night — with clear signs for when to call the doctor.",
                "إجابات هادئة عن الأسئلة التي تُقلق الأهل الجدد ليلًا — مع علامات واضحة لمتى يجب الاتصال بالطبيب."))
            .font(.subheadline)
            .foregroundStyle(Palette.inkSoft)
    }

    private var emergencyLink: some View {
        NavigationLink(value: "emergency") {
            HStack(spacing: 14) {
                IconBlob(icon: .help, tint: Palette.alert, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("When to get help right away", "متى تطلب المساعدة فورًا"))
                        .font(.headline)
                        .foregroundStyle(Palette.ink)
                    Text(tr("Emergency signs every parent should know", "علامات الطوارئ التي يجب أن يعرفها كل والد"))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
                Spacer()
                Image(systemName: L10n.isArabic ? "chevron.left" : "chevron.right").foregroundStyle(Palette.inkFaint)
            }
            .card(padding: 16, fill: Palette.alertSoft.opacity(0.6))
        }
        .buttonStyle(.plain)
    }

    private func section(title: String, icon: BMIcon? = nil, articles: [NormalArticle]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let icon { BMIconView(icon: icon, size: 22, color: Palette.clay) }
                Text(title).font(.serif(.title3)).foregroundStyle(Palette.ink)
            }
            .padding(.horizontal, 4)
            VStack(spacing: 0) {
                ForEach(articles) { a in
                    NavigationLink(value: a.id) {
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
                            Image(systemName: L10n.isArabic ? "chevron.left" : "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Palette.inkFaint)
                        }
                        .padding(.vertical, 14)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if a.id != articles.last?.id { Divider().overlay(Palette.hairline).padding(.leading, 36) }
                }
            }
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
        }
    }
}

// MARK: - Article

struct ArticleView: View {
    let article: NormalArticle
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var unlocked: Bool { article.isFree || store.isPremium }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Eyebrow(text: article.topic.title.text, tint: Palette.clay)
                Text(article.question.text)
                    .font(.serifSize(30))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                VerdictBadge(verdict: article.verdict)

                if unlocked {
                    Text(article.answer.text)
                        .font(.body)
                        .foregroundStyle(Palette.ink)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                    list(title: tr("What helps", "ما الذي يساعد"), symbol: "hand.thumbsup", tint: Palette.sage, items: article.helps)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(article.answer.text)
                            .font(.body)
                            .foregroundStyle(Palette.ink)
                            .lineLimit(2)
                            .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
                        Button(tr("Read the full answer with Plus", "اقرأ الإجابة كاملة مع بلس")) {
                            state.paywallReason = .guide
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }

                list(title: tr("Call your doctor if", "اتصل بالطبيب إذا"), symbol: "phone", tint: Palette.alert, items: article.callIf)

                if let baby = state.activeBaby {
                    AskDoctorButton(baby: baby, question: article.question.text)
                }

                Text(tr("General information based on AAP, CDC and WHO guidance — not a diagnosis. If something feels wrong, trust your instincts and call.",
                        "معلومات عامة مبنية على إرشادات AAP وCDC ومنظمة الصحة العالمية — وليست تشخيصًا. إن شعرت أن هناك خطبًا ما، ثق بإحساسك واتصل."))
                    .font(.caption)
                    .foregroundStyle(Palette.inkFaint)
            }
            .padding(Metrics.pad)
            .readableWidth()
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: shareText) { Image(systemName: "square.and.arrow.up") }
            }
        }
    }

    private var shareText: String {
        var text = article.question.text + "\n\n" + article.verdict.label.text
        if unlocked { text += "\n\n" + article.answer.text }
        text += "\n\n" + tr("Call your doctor if:", "اتصل بالطبيب إذا:") + "\n" + article.callIf.map { "• " + $0.text }.joined(separator: "\n")
        text += "\n\n— BabyMeter"
        return text
    }

    private func list(title: String, symbol: String, tint: Color, items: [LText]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .foregroundStyle(tint)
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(tint).frame(width: 6, height: 6)
                    Text(item.text)
                        .font(.subheadline)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .card(padding: 18, fill: tint == Palette.alert ? Palette.alertSoft.opacity(0.5) : Palette.surface)
    }
}

// MARK: - Emergency

struct EmergencyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(tr("Get help right away", "اطلب المساعدة فورًا"))
                    .font(.serifSize(30))
                    .foregroundStyle(Palette.ink)
                Text(tr("Call your local emergency number or go to the nearest emergency department if your baby has any of these:",
                        "اتصل برقم الطوارئ المحلي أو توجّه إلى أقرب قسم طوارئ إن ظهرت على طفلك أيّ من هذه العلامات:"))
                    .font(.body)
                    .foregroundStyle(Palette.ink)
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(NormalGuide.emergencySigns, id: \.self) { sign in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Palette.alert)
                            Text(sign.text)
                                .font(.subheadline)
                                .foregroundStyle(Palette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .card(padding: 18, fill: Palette.alertSoft.opacity(0.5))
                Text(tr("And always: if you feel something is wrong, call. You know your baby best.",
                        "ودائمًا: إن شعرت أن هناك خطبًا ما، اتصل. أنت أعرف الناس بطفلك."))
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                Text(tr("Never shake a baby. If crying feels like too much, lay your baby safely on their back in the crib, step away, and call someone you trust.",
                        "لا تهزّ الطفل بعنف أبدًا. إن أصبح البكاء أكثر من طاقتك، ضع طفلك بأمان على ظهره في سريره، وابتعد قليلًا، واتصل بشخص تثق به."))
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
            }
            .padding(Metrics.pad)
            .readableWidth()
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
    }
}
