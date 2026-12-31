import SwiftUI
import Charts

/// Growth = development (milestones) + body (WHO curves). Both answer "is my baby on track?"
struct GrowView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store

    enum Pane: Hashable { case milestones, body, teething }
    @State private var section: Pane = ScreenshotMode.demoScreen == "teething" ? .teething
        : ScreenshotMode.demoScreen == "growth" ? .body : .milestones
    @State private var checkpoint: Int = 0
    @State private var showDoctorNotes = false
    @State private var showAddGrowth = false
    @State private var measure: GrowthMeasure = .weight

    private var age: BabyAge { baby.age }
    private var current: Int { Milestones.currentCheckpoint(devMonths: age.developmentalMonths) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    FluidSegmented(options: [(value: Pane.milestones, title: tr("Milestones", "المهارات")),
                                             (value: Pane.body, title: tr("Weight", "الوزن")),
                                             (value: Pane.teething, title: tr("Teething", "التسنين"))],
                                   selection: $section)

                    ZStack {
                        switch section {
                        case .milestones:
                            milestones.transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
                        case .body:
                            growth.transition(.opacity.combined(with: .scale(scale: 0.98)))
                        case .teething:
                            TeethingView(baby: baby)
                                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .trailing).combined(with: .opacity)))
                        }
                    }
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.bottom, 30)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(tr("Growth", "النمو"))
            .onAppear { if checkpoint == 0 { checkpoint = current } }
            .onChange(of: baby.birthDate) { _, _ in checkpoint = current }
            .sheet(isPresented: $showDoctorNotes) { DoctorNotesView(baby: baby) }
            .sheet(isPresented: $showAddGrowth) { GrowthEditor(baby: baby) }
        }
    }

    // MARK: Milestones

    private var isLocked: Bool { checkpoint > current && !store.isPremium }

    private var milestones: some View {
        VStack(spacing: 18) {
            checkpointPicker
            if isLocked {
                lockedCheckpoint
            } else {
                checkpointSummary
                ForEach(MilestoneArea.allCases) { area in
                    let items = Milestones.items(at: checkpoint).filter { $0.area == area }
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                BMIconView(icon: area.icon, size: 22, color: area.tint, drawTrigger: checkpoint)
                                Text(area.title.text)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(area.tint)
                            }
                            ForEach(items) { m in
                                MilestoneRow(baby: baby, milestone: m)
                                if m.id != items.last?.id { Divider().overlay(Palette.hairline) }
                            }
                        }
                        .card(padding: 18)
                    }
                }
                Text(tr("Source: CDC & AAP \"Learn the Signs. Act Early.\" milestone checklists (2022). These are skills at least 3 in 4 children have by this age.",
                        "المصدر: قوائم مهارات CDC وAAP «تعلّم العلامات. تصرّف مبكرًا» (2022). وهي مهارات يتقنها 3 من كل 4 أطفال على الأقل بهذا العمر."))
                    .font(.caption)
                    .foregroundStyle(Palette.inkFaint)
            }
        }
    }

    private var checkpointPicker: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Milestones.checkpoints, id: \.self) { cp in
                        Button {
                            withAnimation(.snappy) { checkpoint = cp }
                        } label: {
                            HStack(spacing: 6) {
                                if cp == current { Circle().fill(checkpoint == cp ? Color.white : Palette.clay).frame(width: 6, height: 6) }
                                Text(Milestones.label(cp))
                                if cp > current && !store.isPremium { Image(systemName: "lock.fill").font(.caption2) }
                            }
                        }
                        .buttonStyle(ChipStyle(selected: checkpoint == cp))
                        .id(cp)
                    }
                }
                .padding(.horizontal, 2)
            }
            .onAppear { proxy.scrollTo(current, anchor: .center) }
        }
    }

    private var checkpointSummary: some View {
        let items = Milestones.items(at: checkpoint)
        let yes = items.filter { baby.answer(for: $0.id) == .yes }.count
        let notYet = items.filter { baby.answer(for: $0.id) == .notYet }
        let passed = Double(checkpoint) <= age.developmentalMonths
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                ZStack {
                    ProgressRing(progress: items.isEmpty ? 0 : Double(yes) / Double(items.count), lineWidth: 7, tint: Palette.sage)
                    VStack(spacing: 0) {
                        Text("\(yes)").font(.serif(.title2))
                        Text("/\(items.count)").font(.caption).foregroundStyle(Palette.inkSoft)
                    }
                }
                .frame(width: 70, height: 70)
                VStack(alignment: .leading, spacing: 4) {
                    Text(passed ? tr("By \(Milestones.label(checkpoint))", "حتى \(Milestones.label(checkpoint))")
                                : tr("Coming up by \(Milestones.label(checkpoint))", "قادم حتى \(Milestones.label(checkpoint))"))
                        .font(.serif(.title2))
                        .foregroundStyle(Palette.ink)
                    Text(passed ? tr("Most babies do these by now. Tap Yes as you see them.", "يتقنها معظم الأطفال الآن. اضغط «نعم» عندما تلاحظها.")
                                : tr("Skills to look out for. Every baby gets there at their own pace.", "مهارات ترقّبها. كل طفل يصل بإيقاعه الخاص."))
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            if passed && !notYet.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label(tr("Worth mentioning to your doctor", "يستحق ذكره للطبيب"), systemImage: "stethoscope")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.butter)
                    Text(tr("\(notYet.count) skill(s) marked \"not yet\". This is not a diagnosis — but acting early helps, so bring it up at the next visit, or sooner if you're worried. If your baby loses a skill they had, call your doctor.",
                            "\(notYet.count) مهارة محددة بـ«ليس بعد». هذا ليس تشخيصًا، لكن التصرف المبكر يساعد، فاذكرها في الزيارة القادمة أو قبلها إن كنت قلقًا. وإن فقد طفلك مهارة كان يتقنها، اتصل بالطبيب."))
                        .font(.footnote)
                        .foregroundStyle(Palette.ink)
                    Button(tr("Prepare notes for the doctor", "جهّز ملاحظات للطبيب")) {
                        state.requirePlus(.milestones, isPremium: store.isPremium) { showDoctorNotes = true }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.clay)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.butterSoft, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
            }
        }
        .card(padding: 20)
    }

    private var lockedCheckpoint: some View {
        VStack(spacing: 14) {
            IconBlob(icon: .growth, tint: Palette.clay, size: 60, drawTrigger: checkpoint)
            Text(tr("See what's coming at \(Milestones.label(checkpoint))", "اكتشف ما القادم في عمر \(Milestones.label(checkpoint))"))
                .font(.serif(.title3))
                .multilineTextAlignment(.center)
            Text(tr("Plus unlocks every checklist to age 3, so you can get ready before each stage.", "بلس يفتح كل القوائم حتى عمر 3 سنوات لتستعد قبل كل مرحلة."))
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.inkSoft)
            Button(tr("Unlock with Plus", "افتح مع بلس")) { state.paywallReason = .milestones }
                .buttonStyle(PrimaryButtonStyle())
        }
        .card(padding: 24)
    }

    // MARK: Growth

    private var entries: [GrowthEntry] {
        baby.growthList.filter { value(of: $0, measure) > 0 }
    }

    private func value(of entry: GrowthEntry, _ m: GrowthMeasure) -> Double {
        switch m {
        case .weight: entry.weightKg
        case .length: entry.lengthCm
        case .head: entry.headCm
        }
    }

    private func display(_ metric: Double, _ m: GrowthMeasure) -> Double {
        m == .weight ? state.units.fromKg(metric) : state.units.fromCm(metric)
    }

    private func formatted(_ metric: Double, _ m: GrowthMeasure) -> String {
        m == .weight ? state.units.weight(metric) : state.units.length(metric)
    }

    private var growth: some View {
        VStack(spacing: 18) {
            FluidSegmented(options: GrowthMeasure.allCases.map { (value: $0, title: $0.title.text) }, selection: $measure)

            latestCard
            chartCard

            Button { showAddGrowth = true } label: {
                Label(tr("Add a measurement", "أضف قياسًا"), systemImage: "plus")
            }
            .buttonStyle(PrimaryButtonStyle())

            if !baby.growthList.isEmpty { historyCard }

            Text(tr("Percentiles use the WHO Child Growth Standards (0–36 months). A steady curve matters more than any single number.",
                    "تُحسب المئينات وفق معايير نمو الطفل لمنظمة الصحة العالمية (0–36 شهرًا). المنحنى الثابت أهم من أي رقم منفرد."))
                .font(.caption)
                .foregroundStyle(Palette.inkFaint)
        }
    }

    @ViewBuilder
    private var latestCard: some View {
        if let last = entries.last, let date = last.date {
            let p = baby.percentile(value(of: last, measure), measure, on: date)
            VStack(alignment: .leading, spacing: 8) {
                Eyebrow(text: tr("Latest · \(date.shortText)", "آخر قياس · \(date.shortText)"))
                Text(formatted(value(of: last, measure), measure))
                    .font(.serifSize(34))
                    .foregroundStyle(Palette.ink)
                if store.isPremium {
                    if let p {
                        Text(WHOGrowth.describe(p).text)
                            .font(.subheadline)
                            .foregroundStyle(p < 3 || p > 97 ? Palette.butter : Palette.sage)
                    } else {
                        Text(tr("These curves start from the due date. Until then, your doctor follows a preterm growth chart.",
                                "تبدأ هذه المنحنيات من موعد الولادة المتوقع. حتى ذلك الحين يتابع طبيبك منحنى خاصًا بالخُدّج."))
                            .font(.footnote)
                            .foregroundStyle(Palette.inkSoft)
                    }
                    if age.usesCorrectedAge {
                        Text(tr("Read at the corrected age, as pediatricians do until 24 months.", "محسوب على العمر المصحّح، كما يفعل أطباء الأطفال حتى 24 شهرًا."))
                            .font(.caption)
                            .foregroundStyle(Palette.inkFaint)
                    }
                } else {
                    Button { state.paywallReason = .growth } label: {
                        Label(tr("See \(baby.displayName)'s percentile", "اعرف مئين \(baby.displayName)"), systemImage: "lock.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.clay)
                    }
                }
            }
            .card(padding: 20)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("No \(measure.title.en.lowercased()) logged yet", "لا يوجد قياس بعد"))
                    .font(.serif(.title3))
                Text(tr("Add measurements from checkups to see \(baby.displayName)'s curve.", "أضف القياسات من زيارات الطبيب لترى منحنى \(baby.displayName)."))
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
            }
            .card(padding: 20)
        }
    }

    private struct CurvePoint: Identifiable {
        let id = UUID()
        let label: String
        let month: Double
        let value: Double
    }

    private var maxMonth: Double { min(36, max(6, (age.monthsDecimal + 3).rounded(.up))) }

    private var curvePoints: [CurvePoint] {
        var points: [CurvePoint] = []
        for curve in WHOGrowth.curves {
            for m in stride(from: 0.0, through: maxMonth, by: 0.5) {
                let v = WHOGrowth.value(z: curve.z, measure: measure, girl: baby.isGirl, months: m)
                points.append(CurvePoint(label: curve.label, month: m, value: display(v, measure)))
            }
        }
        return points
    }

    private var chartCard: some View {
        let curves = curvePoints
        let babyPoints: [(Double, Double)] = entries.compactMap { e in
            guard let d = e.date,
                  let months = BabyAge(birthDate: baby.birth, gestationalWeeks: baby.weeksAtBirth, now: d).growthMonths else { return nil }
            return (months, display(value(of: e, measure), measure))
        }
        let allValues = curves.map(\.value) + babyPoints.map { $0.1 }
        let lo = (allValues.min() ?? 0) * 0.95
        let hi = (allValues.max() ?? 1) * 1.03

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("WHO curve", "منحنى منظمة الصحة العالمية")).font(.headline)
                Spacer()
                Text(measure == .weight ? state.units.weightUnit : state.units.lengthUnit)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
            }
            Chart {
                ForEach(curves) { p in
                    LineMark(x: .value("Month", p.month), y: .value("Value", p.value), series: .value("Percentile", "p\(p.label)"))
                        .foregroundStyle(p.label == "50" ? Palette.sage : Palette.inkFaint.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: p.label == "50" ? 1.6 : 0.8, dash: p.label == "50" ? [] : [3, 4]))
                        .interpolationMethod(.catmullRom)
                }
                ForEach(Array(babyPoints.enumerated()), id: \.offset) { _, point in
                    LineMark(x: .value("Month", point.0), y: .value("Value", point.1), series: .value("Percentile", "baby"))
                        .foregroundStyle(Palette.clay)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                    PointMark(x: .value("Month", point.0), y: .value("Value", point.1))
                        .foregroundStyle(Palette.clay)
                        .symbolSize(60)
                }
            }
            .chartXScale(domain: 0...maxMonth)
            .chartYScale(domain: lo...hi)
            .chartXAxisLabel(age.usesCorrectedAge ? tr("Corrected age (months)", "العمر المصحّح (أشهر)") : tr("Age (months)", "العمر (أشهر)"))
            .frame(height: 260)
            .blur(radius: store.isPremium ? 0 : 6)
            .overlay {
                if !store.isPremium {
                    Button { state.paywallReason = .growth } label: {
                        Label(tr("Unlock growth curves", "افتح منحنيات النمو"), systemImage: "lock.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.onAccent)
                            .padding(.horizontal, 18).padding(.vertical, 12)
                            .background(Palette.clay, in: Capsule())
                    }
                }
            }
            HStack(spacing: 14) {
                legend(Palette.clay, baby.displayName)
                legend(Palette.sage, tr("50th", "المئين 50"))
                legend(Palette.inkFaint, tr("3rd–97th", "المئين 3–97"))
            }
        }
        .card(padding: 18)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 14, height: 3)
            Text(text).font(.caption).foregroundStyle(Palette.inkSoft)
        }
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("History", "السجل")).font(.headline)
            ForEach(baby.growthList.reversed(), id: \.objectID) { e in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.date?.longText ?? "").font(.subheadline.weight(.semibold))
                        Text(BabyAge.text(birthDate: baby.birth, at: e.date ?? .now)).font(.caption).foregroundStyle(Palette.inkSoft)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        if e.weightKg > 0 { Text(state.units.weight(e.weightKg)).font(.footnote) }
                        if e.lengthCm > 0 { Text(state.units.length(e.lengthCm)).font(.footnote) }
                        if e.headCm > 0 { Text(tr("Head ", "الرأس ") + state.units.length(e.headCm)).font(.footnote) }
                    }
                    .foregroundStyle(Palette.ink)
                }
                .padding(.vertical, 6)
                .contextMenu {
                    Button(role: .destructive) { Persistence.shared.delete(e) } label: {
                        Label(tr("Delete", "حذف"), systemImage: "trash")
                    }
                }
                Divider().overlay(Palette.hairline)
            }
        }
        .card(padding: 18)
    }
}

// MARK: - Milestone row

struct MilestoneRow: View {
    @ObservedObject var baby: Baby
    let milestone: Milestone
    var compact = false
    @Environment(AppState.self) private var state

    private var answer: MilestoneAnswer { baby.answer(for: milestone.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                if compact {
                    BMIconView(icon: milestone.area.icon, size: 18, color: milestone.area.tint)
                        .frame(width: 20)
                        .padding(.top, 1)
                }
                Text(milestone.text.text)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                answerButton(.yes, title: tr("Yes", "نعم"), symbol: "checkmark", tint: Palette.sage)
                answerButton(.notYet, title: tr("Not yet", "ليس بعد"), symbol: "hourglass", tint: Palette.butter)
                Spacer()
                if answer == .yes, let date = baby.check(for: milestone.id)?.date {
                    Text(date.shortText).font(.caption).foregroundStyle(Palette.inkFaint)
                }
            }
        }
        .sensoryFeedback(.success, trigger: answer == .yes)
    }

    private func answerButton(_ value: MilestoneAnswer, title: String, symbol: String, tint: Color) -> some View {
        let selected = answer == value
        return Button {
            set(selected ? .unanswered : value)
        } label: {
            Label(title, systemImage: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? Palette.onAccent : tint)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(selected ? tint : tint.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func set(_ value: MilestoneAnswer) {
        let persistence = Persistence.shared
        let check = baby.check(for: milestone.id) ?? {
            let c = persistence.make(MilestoneCheck.self, for: baby)
            c.uuid = UUID()
            c.milestoneID = milestone.id
            c.baby = baby
            return c
        }()
        let wasYes = check.status == MilestoneAnswer.yes.rawValue
        check.status = value.rawValue
        check.date = value == .unanswered ? nil : .now
        check.updatedBy = state.displayAuthor
        persistence.save()
        baby.objectWillChange.send()
        if value == .yes && !wasYes { celebrate() } else { Haptics.select() }
    }

    private func celebrate() {
        let siblings = Milestones.items(at: milestone.months)
        let allDone = siblings.allSatisfy { baby.answer(for: $0.id) == .yes }
        let name = baby.displayName
        if allDone {
            Celebrations.shared.celebrate(
                tr("\(name) has every \(Milestones.label(milestone.months)) skill!", "\(name) أتقن كل مهارات \(Milestones.label(milestone.months))!"),
                subtitle: tr("A whole stage, complete. Take a moment to enjoy this.", "مرحلة كاملة اكتملت. خذ لحظة لتستمتع بها."),
                icon: .sparkle, big: true)
        } else {
            Celebrations.shared.celebrate(
                tr("Look at \(name) go!", "خطوة جديدة لـ\(name)!"),
                subtitle: milestone.text.text,
                icon: milestone.area.icon)
        }
    }
}

// MARK: - Growth editor

struct GrowthEditor: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now
    @State private var weight = ""
    @State private var length = ""
    @State private var head = ""

    private func number(_ s: String) -> Double? {
        let normalized = s.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "٫", with: ".")
        return Double(normalized)
    }

    private var canSave: Bool {
        [weight, length, head].contains { (number($0) ?? 0) > 0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    DatePicker(tr("Date", "التاريخ"), selection: $date, in: min(baby.birth, .now)...Date.now, displayedComponents: .date)
                    Section {
                        field(tr("Weight", "الوزن"), state.units.weightUnit, $weight)
                        field(tr("Length / height", "الطول"), state.units.lengthUnit, $length)
                        field(tr("Head circumference", "محيط الرأس"), state.units.lengthUnit, $head)
                    } footer: {
                        Text(tr("Fill in whatever you have — one number is enough.", "أدخل ما لديك — رقم واحد يكفي."))
                    }
                }
                .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .navigationTitle(tr("New measurement", "قياس جديد"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) { save() }.disabled(!canSave)
                }
            }
        }
    }

    private func field(_ title: String, _ unit: String, _ text: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 110)
            Text(unit).foregroundStyle(Palette.inkSoft)
        }
    }

    private func save() {
        let p = Persistence.shared
        let entry = p.make(GrowthEntry.self, for: baby)
        entry.uuid = UUID()
        entry.date = date
        entry.baby = baby
        entry.createdBy = state.displayAuthor
        if let w = number(weight), w > 0 { entry.weightKg = state.units.toKg(w) }
        if let l = number(length), l > 0 { entry.lengthCm = state.units.toCm(l) }
        if let h = number(head), h > 0 { entry.headCm = state.units.toCm(h) }
        p.save()
        baby.objectWillChange.send()
        dismiss()
    }
}

// MARK: - Doctor notes

struct DoctorNotesView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var extra = ""

    private var report: String {
        let age = baby.age
        var lines: [String] = []
        lines.append(tr("BabyMeter — notes for the doctor", "بيبي ميتر — ملاحظات للطبيب"))
        lines.append("\(baby.displayName) · \(baby.birth.longText)")
        lines.append(tr("Age: \(age.text)", "العمر: \(age.text)"))
        if age.usesCorrectedAge {
            lines.append(tr("Born at \(baby.weeksAtBirth) weeks · corrected age \(age.correctedText)", "وُلد في الأسبوع \(baby.weeksAtBirth) · العمر المصحّح \(age.correctedText)"))
        }
        lines.append("")
        let passed = Milestones.checkpoints.filter { Double($0) <= age.developmentalMonths + 0.25 }
        var anyNotYet = false
        for cp in passed {
            let notYet = Milestones.items(at: cp).filter { baby.answer(for: $0.id) == .notYet }
            if notYet.isEmpty { continue }
            anyNotYet = true
            lines.append(tr("Not yet seen — \(Milestones.label(cp)) checklist:", "لم تُلاحظ بعد — قائمة \(Milestones.label(cp)):"))
            for m in notYet { lines.append("• \(m.text.text) (\(m.area.title.text))") }
            lines.append("")
        }
        if !anyNotYet {
            lines.append(tr("No milestones marked \"not yet\".", "لا توجد مهارات محددة بـ«ليس بعد»."))
            lines.append("")
        }
        if let last = baby.growthList.last, let date = last.date {
            lines.append(tr("Latest measurements (\(date.longText)):", "آخر القياسات (\(date.longText)):"))
            func who(_ value: Double, _ m: GrowthMeasure) -> String {
                baby.percentile(value, m, on: date).map { tr(" — WHO P\(Int($0.rounded()))", " — مئين \(Int($0.rounded()))") } ?? ""
            }
            if last.weightKg > 0 {
                lines.append(tr("• Weight \(state.units.weight(last.weightKg))", "• الوزن \(state.units.weight(last.weightKg))") + who(last.weightKg, .weight))
            }
            if last.lengthCm > 0 {
                lines.append(tr("• Length \(state.units.length(last.lengthCm))", "• الطول \(state.units.length(last.lengthCm))") + who(last.lengthCm, .length))
            }
            if last.headCm > 0 {
                lines.append(tr("• Head \(state.units.length(last.headCm))", "• محيط الرأس \(state.units.length(last.headCm))") + who(last.headCm, .head))
            }
            lines.append("")
        }
        if !extra.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append(tr("Parent's questions:", "أسئلة الوالدين:"))
            lines.append(extra)
        }
        return lines.joined(separator: "\n")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(tr("Add your questions", "أضف أسئلتك"))
                        .font(.headline)
                    TextField(tr("e.g. Is it normal that…", "مثال: هل من الطبيعي أن…"), text: $extra, axis: .vertical)
                        .lineLimit(3...8)
                        .padding(14)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
                    Text(report)
                        .font(.callout.monospaced())
                        .foregroundStyle(Palette.ink)
                        .textSelection(.enabled)
                        .card()
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(tr("Doctor notes", "ملاحظات للطبيب"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Close", "إغلاق")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    ShareLink(item: report) { Label(tr("Share", "مشاركة"), systemImage: "square.and.arrow.up") }
                }
            }
        }
    }
}
