import SwiftUI
import CoreData

// MARK: - Reading health notes

extension CareLog {
    var healthKind: HealthKind? { HealthKind(rawValue: kind ?? "") }

    /// Medicine: "name\ndose". Symptom: "cough,rash\nnote".
    var lines: [String] { (detail ?? "").components(separatedBy: "\n") }
    var medicineName: String { lines.first ?? "" }
    var medicineDose: String { lines.count > 1 ? lines[1] : "" }
    var symptoms: [SymptomChoice] { (lines.first ?? "").split(separator: ",").compactMap { SymptomChoice(rawValue: String($0)) } }
    var symptomNote: String { lines.count > 1 ? lines.dropFirst().joined(separator: "\n") : "" }

    var healthTitle: String {
        switch healthKind {
        case .temperature: return TempUnit.text(amount)
        case .medicine: return [medicineName, medicineDose].filter { !$0.isEmpty }.joined(separator: " · ")
        case .symptom: return (symptoms.map(\.title.text) + [symptomNote].filter { !$0.isEmpty }).joined(separator: L10n.isArabic ? "، " : ", ")
        case .question: return detail ?? ""
        case nil: return ""
        }
    }
}

extension Baby {
    var questions: [CareLog] { healthList.filter { $0.healthKind == .question }.sorted { ($0.start ?? .distantPast) < ($1.start ?? .distantPast) } }
    var openQuestions: [CareLog] { questions.filter { $0.end == nil } }

    func recentHealth(days: Double) -> [CareLog] {
        let since = Date.now.addingTimeInterval(-days * 86400)
        return healthList.filter { $0.healthKind != .question && ($0.start ?? .distantPast) >= since }
    }

    var lastTemperature: CareLog? { healthList.first { $0.healthKind == .temperature } }
    var lastMedicine: CareLog? { healthList.first { $0.healthKind == .medicine } }

    /// When the current fever began: the first reading at or over 38 °C in an unbroken run of feverish readings.
    var feverHours: Double {
        let temps = healthList.filter { $0.healthKind == .temperature }   // newest first
        guard let latest = temps.first, latest.amount >= FeverAdvice.feverC else { return 0 }
        var start = latest.start ?? .now
        for t in temps.dropFirst() {
            guard t.amount >= FeverAdvice.feverC, let d = t.start, start.timeIntervalSince(d) < 36 * 3600 else { break }
            start = d
        }
        return Date.now.timeIntervalSince(start) / 3600
    }

    var feverLevel: FeverAdvice.Level {
        guard let t = lastTemperature, let at = t.start, Date.now.timeIntervalSince(at) < 24 * 3600 else { return .none }
        return FeverAdvice.level(tempC: t.amount, ageDays: age.days, feverHours: feverHours)
    }

    /// A sick day: something was logged in the last two days.
    var isSickDay: Bool { !recentHealth(days: 2).isEmpty }

    /// Skills marked "not yet" for an age the baby has already reached: worth asking about.
    var milestonesToDiscuss: [Milestone] {
        let current = Milestones.currentCheckpoint(devMonths: age.developmentalMonths)
        return Milestones.all.filter { $0.months <= current && answer(for: $0.id) == .notYet }
    }
}

@MainActor
enum HealthLog {
    @discardableResult
    static func add(_ kind: HealthKind, to baby: Baby, detail: String? = nil, tempC: Double = 0, at date: Date = .now, by author: String) -> CareLog {
        let p = Persistence.shared
        let entry = p.make(CareLog.self, for: baby)
        entry.uuid = UUID()
        entry.kind = kind.rawValue
        entry.start = date
        entry.amount = tempC
        entry.detail = detail
        entry.createdBy = author
        entry.baby = baby
        p.save()
        baby.objectWillChange.send()
        return entry
    }

    static func ago(_ date: Date?) -> String {
        guard let date else { return "" }
        let minutes = max(0, Int(Date.now.timeIntervalSince(date) / 60))
        if minutes < 1 { return tr("just now", "الآن") }
        if minutes < 60 { return tr("\(minutes) min ago", "قبل \(Count.make(minutes, "", "", "دقيقة", "دقيقتين", "دقائق", "دقيقة"))") }
        let h = minutes / 60, m = minutes % 60
        let hours = Count.make(h, "", "", "ساعة", "ساعتين", "ساعات", "ساعة")
        let rest = Count.make(m, "", "", "دقيقة", "دقيقتين", "دقائق", "دقيقة")
        if h < 24 { return m == 0 ? tr("\(h) h ago", "قبل \(hours)") : tr("\(h) h \(m) min ago", "قبل \(hours) و\(rest)") }
        return date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }
}

// MARK: - The doctor visit kit

/// Everything for the next check-up and for sick days, shared between both parents:
/// the next visit, the questions to ask, a temperature, medicine and symptom log,
/// and a one-page report to hand to the pediatrician.
struct DoctorVisitView: View {
    @ObservedObject var baby: Baby
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store

    @State private var newQuestion = ""
    @State private var entry: Entry?
    @State private var reportURL: URL?
    @State private var preparing = false
    @FocusState private var questionFocused: Bool

    enum Entry: String, Identifiable { case temperature, medicine, symptom; var id: String { rawValue } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    nextVisit
                    sickDay
                    questions
                    history
                    report
                    Text(tr("Notes from parents, not a diagnosis. For doses, ask your pediatrician or pharmacist. In an emergency, call your local emergency number.",
                            "ملاحظات من الأهل وليست تشخيصًا. اسأل طبيب الأطفال أو الصيدلي عن الجرعات. في الطوارئ اتصل برقم الطوارئ المحلي."))
                        .font(.caption)
                        .foregroundStyle(Palette.inkFaint)
                }
                .padding(Metrics.pad)
                .padding(.bottom, 30)
                .readableWidth()
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .navigationTitle(tr("Doctor visit", "زيارة الطبيب"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } }
            }
            .sheet(item: $entry) { e in
                switch e {
                case .temperature: TemperatureEntry(baby: baby)
                case .medicine: MedicineEntry(baby: baby)
                case .symptom: SymptomEntry(baby: baby)
                }
            }
        }
        .paywallHost()
    }

    // MARK: Next check-up

    @ViewBuilder
    private var nextVisit: some View {
        if let next = WellVisit.next(for: baby) {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: tr("Next check-up", "الفحص القادم"), tint: Palette.sky)
                Text(next.visit.title.text)
                    .font(.serif(.title2))
                    .foregroundStyle(Palette.ink)
                Text(whenText(next.date))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.clay)
                Text(next.visit.focus.text)
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Text(tr("Your clinic sets the exact date and which vaccines are given.", "عيادتك تحدد الموعد بالضبط وأي التطعيمات تُعطى."))
                    .font(.caption)
                    .foregroundStyle(Palette.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(fill: Palette.skySoft.opacity(0.7))
        }
    }

    private func whenText(_ date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now), to: Calendar.current.startOfDay(for: date)).day ?? 0
        if days < -1 { return tr("Due now (around \(date.formatted(date: .abbreviated, time: .omitted)))", "موعده الآن (حوالي \(date.formatted(date: .abbreviated, time: .omitted)))") }
        if days <= 0 { return tr("Due now", "موعده الآن") }
        if days == 1 { return tr("Tomorrow", "غدًا") }
        if days < 14 { return tr("In \(days) days", "بعد \(Count.make(days, "", "", "يوم", "يومين", "أيام", "يومًا"))") }
        return tr("Around \(date.formatted(date: .abbreviated, time: .omitted))", "حوالي \(date.formatted(date: .abbreviated, time: .omitted))")
    }

    // MARK: Sick day

    private var sickDay: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("Sick day log", "سجل المرض"),
                          subtitle: tr("Shared with the family. No more \"did you already give it?\"", "مشترك مع العائلة. لا مزيد من «هل أعطيته الدواء؟»"))
            if baby.isSickDay || baby.lastTemperature != nil { SickStatus(baby: baby) }
            HStack(spacing: 10) {
                logButton(tr("Temperature", "الحرارة"), "thermometer.medium", Palette.alert) { entry = .temperature }
                logButton(tr("Medicine", "دواء"), "pills.fill", Palette.sky) { entry = .medicine }
                logButton(tr("Symptom", "عَرَض"), "list.bullet.clipboard", Palette.butter) { entry = .symptom }
            }
        }
    }

    private func logButton(_ title: String, _ symbol: String, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: { Haptics.tap(); action() }) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.title3).foregroundStyle(tint)
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.pressable)
    }

    // MARK: Questions

    private var questions: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("Questions to ask", "أسئلة للطبيب"),
                          subtitle: tr("Write them down when they come up. Tick them off at the visit.", "اكتبها وقت ما تخطر لك، وأشّر عليها في الزيارة."))
            HStack(spacing: 10) {
                TextField(tr("Is it normal that…", "هل من الطبيعي أن…"), text: $newQuestion, axis: .vertical)
                    .focused($questionFocused)
                    .submitLabel(.done)
                    .onSubmit(addQuestion)
                    .lineLimit(1...3)
                Button(action: addQuestion) {
                    Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Palette.clay)
                }
                .disabled(newQuestion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel(tr("Add question", "أضف سؤالًا"))
            }
            .padding(14)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            let all = baby.questions
            if !all.isEmpty {
                VStack(spacing: 0) {
                    ForEach(all, id: \.objectID) { q in
                        QuestionRow(question: q) { toggle(q) } delete: { Persistence.shared.delete(q); baby.objectWillChange.send() }
                        if q.objectID != all.last?.objectID { Divider().overlay(Palette.hairline).padding(.leading, 44) }
                    }
                }
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            let suggestions = baby.milestonesToDiscuss.prefix(3).filter { m in !all.contains { $0.detail == suggestion(for: m) } }
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("Suggested from \(baby.displayName)'s skills", "مقترحة من مهارات \(baby.displayName)"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.inkSoft)
                    ForEach(Array(suggestions)) { m in
                        Button {
                            HealthLog.add(.question, to: baby, detail: suggestion(for: m), by: state.displayAuthor)
                            Haptics.tap()
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "plus").font(.caption.weight(.bold)).foregroundStyle(Palette.clay).padding(.top, 3)
                                Text(suggestion(for: m)).font(.subheadline).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .background(Palette.claySoft.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }
        }
    }

    private func suggestion(for m: Milestone) -> String {
        tr("Not yet: \"\(m.text.en)\" (usually by \(Milestones.label(m.months))). Should we watch it?",
           "ليس بعد: «\(m.text.ar)» (عادةً بعمر \(Milestones.label(m.months))). هل نراقبه؟")
    }

    private func addQuestion() {
        let text = newQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        HealthLog.add(.question, to: baby, detail: text, by: state.displayAuthor)
        newQuestion = ""
        Haptics.tap(.medium)
    }

    private func toggle(_ q: CareLog) {
        q.end = q.end == nil ? .now : nil
        Persistence.shared.save()
        baby.objectWillChange.send()
        Haptics.select()
    }

    // MARK: History

    @ViewBuilder
    private var history: some View {
        let items = baby.recentHealth(days: 14)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: tr("Last 14 days", "آخر 14 يومًا"))
                VStack(spacing: 0) {
                    ForEach(items, id: \.objectID) { item in
                        HealthRow(log: item)
                            .contextMenu {
                                Button(role: .destructive) { Persistence.shared.delete(item); baby.objectWillChange.send() } label: {
                                    Label(tr("Delete", "حذف"), systemImage: "trash")
                                }
                            }
                        if item.objectID != items.last?.objectID { Divider().overlay(Palette.hairline).padding(.leading, 52) }
                    }
                }
                .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: Report

    private var report: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("Visit report", "تقرير الزيارة"),
                          subtitle: tr("One page for the pediatrician: growth, skills to discuss, sick days, feeds and sleep, and your questions.",
                                       "صفحة واحدة لطبيب الأطفال: النمو، المهارات للنقاش، أيام المرض، الرضاعة والنوم، وأسئلتك."))
            if let reportURL {
                ShareLink(item: reportURL, preview: SharePreview(tr("\(baby.displayName) visit report", "تقرير زيارة \(baby.displayName)"))) {
                    Label(tr("Share or print the report", "شارك أو اطبع التقرير"), systemImage: "square.and.arrow.up")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button {
                    state.requirePlus(.visitReport, isPremium: store.isPremium) { makeReport() }
                } label: {
                    HStack {
                        if preparing { ProgressView().tint(Palette.onAccent) }
                        Label(tr("Prepare the report", "جهّز التقرير"), systemImage: "doc.text")
                        if !store.isPremium { Text("PLUS").font(.caption2.weight(.heavy)).padding(.horizontal, 6).padding(.vertical, 2).background(.white.opacity(0.25), in: Capsule()) }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(preparing)
            }
        }
    }

    private func makeReport() {
        preparing = true
        Task { @MainActor in
            reportURL = VisitReport.pdf(for: baby, author: state.displayAuthor)
            preparing = false
            if reportURL != nil { Haptics.success() }
        }
    }
}

// MARK: - Rows

private struct QuestionRow: View {
    @ObservedObject var question: CareLog
    let toggle: () -> Void
    let delete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: toggle) {
                Image(systemName: question.end == nil ? "circle" : "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(question.end == nil ? Palette.inkFaint : Palette.sage)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(question.end == nil ? tr("Mark as asked", "تم السؤال") : tr("Mark as not asked", "لم يُسأل بعد"))
            VStack(alignment: .leading, spacing: 3) {
                Text(question.detail ?? "")
                    .font(.subheadline)
                    .foregroundStyle(question.end == nil ? Palette.ink : Palette.inkFaint)
                    .strikethrough(question.end != nil)
                if let by = question.createdBy, !by.isEmpty {
                    Text(by).font(.caption2).foregroundStyle(Palette.inkFaint)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive, action: delete) { Label(tr("Delete", "حذف"), systemImage: "trash") }
        }
    }
}

struct HealthRow: View {
    @ObservedObject var log: CareLog

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body)
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(log.healthTitle)
                    .font(.subheadline.weight(log.healthKind == .temperature ? .semibold : .regular))
                    .foregroundStyle(log.healthKind == .temperature && log.amount >= FeverAdvice.feverC ? Palette.alert : Palette.ink)
                    .lineLimit(2)
                Text([(log.start ?? .now).formatted(.dateTime.weekday(.abbreviated).hour().minute()), log.createdBy ?? ""]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(Palette.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 12)
    }

    private var symbol: String {
        switch log.healthKind {
        case .temperature: "thermometer.medium"
        case .medicine: "pills.fill"
        case .symptom: "list.bullet.clipboard"
        default: "questionmark.bubble"
        }
    }

    private var tint: Color {
        switch log.healthKind {
        case .temperature: Palette.alert
        case .medicine: Palette.sky
        default: Palette.butter
        }
    }
}

/// The last temperature, the fever advice for this age, and the last medicine with how long ago.
struct SickStatus: View {
    @ObservedObject var baby: Baby

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let t = baby.lastTemperature {
                HStack(alignment: .firstTextBaseline) {
                    Text(TempUnit.text(t.amount))
                        .font(.serifSize(34))
                        .foregroundStyle(t.amount >= FeverAdvice.feverC ? Palette.alert : Palette.sage)
                    Text(HealthLog.ago(t.start)).font(.subheadline).foregroundStyle(Palette.inkSoft)
                    Spacer()
                }
                let level = baby.feverLevel
                if level != .none {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: level >= .call ? "phone.fill" : "info.circle.fill")
                            .foregroundStyle(level >= .call ? Palette.alert : Palette.butter)
                        Text(FeverAdvice.message(level, name: baby.displayName).text)
                            .font(.subheadline.weight(level >= .call ? .semibold : .regular))
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background((level >= .call ? Palette.alertSoft : Palette.butterSoft), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            if let m = baby.lastMedicine, let at = m.start, Date.now.timeIntervalSince(at) < 48 * 3600 {
                HStack(spacing: 10) {
                    Image(systemName: "pills.fill").foregroundStyle(Palette.sky)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Last medicine: \(m.healthTitle)", "آخر دواء: \(m.healthTitle)"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                        Text([HealthLog.ago(at), m.createdBy.map { tr("given by \($0)", "أعطاه \($0)") } ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(Palette.inkSoft)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

// MARK: - Entry sheets

private struct TemperatureEntry: View {
    @ObservedObject var baby: Baby
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    @State private var value = TempUnit.fromCelsius(37.0)
    @State private var at = Date.now

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Text(String(format: "%.1f%@", value, TempUnit.symbol))
                    .font(.serifSize(64))
                    .foregroundStyle(TempUnit.toCelsius(value) >= FeverAdvice.feverC ? Palette.alert : Palette.ink)
                    .contentTransition(.numericText(value: value))
                    .animation(.snappy, value: value)
                HStack(spacing: 18) {
                    stepButton("minus") { value = max(TempUnit.range.lowerBound, value - TempUnit.step) }
                    Slider(value: $value, in: TempUnit.range, step: TempUnit.step).tint(Palette.clay)
                    stepButton("plus") { value = min(TempUnit.range.upperBound, value + TempUnit.step) }
                }
                DatePicker(tr("Time", "الوقت"), selection: $at, in: ...Date.now)
                let level = FeverAdvice.level(tempC: TempUnit.toCelsius(value), ageDays: baby.age.days, feverHours: baby.feverHours)
                if level != .none {
                    Text(FeverAdvice.message(level, name: baby.displayName).text)
                        .font(.footnote)
                        .foregroundStyle(level >= .call ? Palette.alert : Palette.inkSoft)
                        .multilineTextAlignment(.center)
                }
                Spacer()
                Button(tr("Save", "حفظ")) {
                    HealthLog.add(.temperature, to: baby, tempC: (TempUnit.toCelsius(value) * 10).rounded() / 10, at: at, by: state.displayAuthor)
                    Haptics.success()
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(Metrics.pad)
            .screenBackground()
            .navigationTitle(tr("Temperature", "الحرارة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } } }
            .onAppear { if let last = baby.lastTemperature { value = TempUnit.fromCelsius(last.amount) } }
        }
        .presentationDetents([.medium, .large])
    }

    private func stepButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptics.select(); action() } label: {
            Image(systemName: symbol).font(.headline).frame(width: 44, height: 44).background(Palette.surface, in: Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Palette.ink)
    }
}

private struct MedicineEntry: View {
    @ObservedObject var baby: Baby
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    @State private var name = ""
    @State private var dose = ""
    @State private var at = Date.now

    private var recentNames: [String] {
        var seen = Set<String>(), out: [String] = []
        for m in baby.healthList where m.healthKind == .medicine {
            let n = m.medicineName
            if !n.isEmpty, seen.insert(n.lowercased()).inserted { out.append(n) }
        }
        return Array(out.prefix(4))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(tr("Medicine name", "اسم الدواء"), text: $name)
                    TextField(tr("Dose given, as on the label (optional)", "الجرعة التي أُعطيت كما على العلبة (اختياري)"), text: $dose)
                    DatePicker(tr("Given at", "وقت الإعطاء"), selection: $at, in: ...Date.now)
                } footer: {
                    Text(tr("BabyMeter records what you gave so both parents can see it. It does not suggest doses: ask your pediatrician or pharmacist.",
                            "يسجّل BabyMeter ما أعطيته ليراه الوالدان. لا يقترح جرعات: اسأل طبيب الأطفال أو الصيدلي."))
                }
                if !recentNames.isEmpty {
                    Section(tr("Recent", "الأخيرة")) {
                        ForEach(recentNames, id: \.self) { n in
                            Button(n) { name = n }.foregroundStyle(Palette.ink)
                        }
                    }
                }
                if let last = baby.lastMedicine, let lastAt = last.start {
                    Section {
                        Label(tr("Last: \(last.healthTitle), \(HealthLog.ago(lastAt))", "الأخير: \(last.healthTitle)، \(HealthLog.ago(lastAt))"), systemImage: "clock")
                            .font(.footnote)
                            .foregroundStyle(Palette.inkSoft)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle(tr("Medicine", "دواء"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) {
                        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        let d = dose.trimmingCharacters(in: .whitespacesAndNewlines)
                        HealthLog.add(.medicine, to: baby, detail: d.isEmpty ? n : n + "\n" + d, at: at, by: state.displayAuthor)
                        Haptics.success()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct SymptomEntry: View {
    @ObservedObject var baby: Baby
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    @State private var picked: Set<SymptomChoice> = []
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ChipFlow(spacing: 8) {
                        ForEach(SymptomChoice.allCases) { s in
                            let on = picked.contains(s)
                            Button {
                                Haptics.select()
                                if on { picked.remove(s) } else { picked.insert(s) }
                            } label: {
                                Text(s.title.text)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(on ? Palette.onAccent : Palette.ink)
                                    .padding(.horizontal, 14).padding(.vertical, 9)
                                    .background(on ? Palette.clay : Palette.surface, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    TextField(tr("Anything else (optional)", "أي شيء آخر (اختياري)"), text: $note, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(14)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    if picked.contains(where: \.isWarning) {
                        Label(tr("Fewer wet diapers or unusual sleepiness can be a sign of dehydration or illness. Call \(baby.displayName)'s doctor.",
                                 "قلة الحفاضات المبللة أو النعاس غير المعتاد قد تكون علامة جفاف أو مرض. اتصل بطبيب \(baby.displayName)."),
                              systemImage: "phone.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.alert)
                    }
                }
                .padding(Metrics.pad)
            }
            .screenBackground()
            .navigationTitle(tr("Symptoms", "الأعراض"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) {
                        let kinds = SymptomChoice.allCases.filter(picked.contains).map(\.rawValue).joined(separator: ",")
                        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        HealthLog.add(.symptom, to: baby, detail: text.isEmpty ? kinds : kinds + "\n" + text, by: state.displayAuthor)
                        Haptics.success()
                        dismiss()
                    }
                    .disabled(picked.isEmpty && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Today card

/// On Today: the next check-up and the open questions, or, on a sick day, the fever and medicine status.
struct DoctorVisitCard: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state

    private func questionsLine(_ n: Int) -> String {
        if n == 0 {
            return tr("Add questions as they come up, then share a one-page report with the doctor.",
                      "أضف أسئلتك وقت ما تخطر لك، ثم شارك تقريرًا من صفحة واحدة مع الطبيب.")
        }
        let count = Count.make(n, "question", "questions", "سؤال واحد جاهز", "سؤالان جاهزان", "أسئلة جاهزة", "سؤالًا جاهزًا")
        return tr("\(count) ready for the visit", "\(count) للزيارة")
    }

    var body: some View {
        Button { Haptics.tap(); state.showDoctorVisit = true } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Label(baby.isSickDay ? tr("Sick day", "يوم مرض") : tr("Doctor visit", "زيارة الطبيب"),
                          systemImage: baby.isSickDay ? "thermometer.medium" : "stethoscope")
                        .font(.serif(.title3))
                        .foregroundStyle(Palette.ink)
                    Spacer()
                    Image(systemName: L10n.isArabic ? "chevron.left" : "chevron.right")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Palette.inkFaint)
                }
                if baby.isSickDay {
                    if let t = baby.lastTemperature, let at = t.start {
                        Text(tr("\(TempUnit.text(t.amount)) \(HealthLog.ago(at))", "\u{200F}\(TempUnit.text(t.amount)) \(HealthLog.ago(at))"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(t.amount >= FeverAdvice.feverC ? Palette.alert : Palette.ink)
                    }
                    if baby.feverLevel >= .call {
                        Text(FeverAdvice.message(baby.feverLevel, name: baby.displayName).text)
                            .font(.footnote.weight(.semibold)).foregroundStyle(Palette.alert)
                            .multilineTextAlignment(.leading)
                    }
                    if let m = baby.lastMedicine, let at = m.start, Date.now.timeIntervalSince(at) < 48 * 3600 {
                        Text(tr("Last medicine \(HealthLog.ago(at)) · \(m.medicineName)", "آخر دواء \(HealthLog.ago(at)) · \(m.medicineName)"))
                            .font(.footnote).foregroundStyle(Palette.inkSoft)
                    }
                } else if let next = WellVisit.next(for: baby) {
                    Text(next.visit.title.text)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.ink)
                    Text(questionsLine(baby.openQuestions.count))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .buttonStyle(.pressable)
    }
}

// MARK: - From a guide answer

/// "Ask the doctor about this": adds the guide question to the list for the next visit.
struct AskDoctorButton: View {
    @ObservedObject var baby: Baby
    let question: String
    @Environment(AppState.self) private var state

    private var added: Bool { baby.openQuestions.contains { $0.detail == question } }

    var body: some View {
        Button {
            guard !added else { state.showDoctorVisit = true; return }
            HealthLog.add(.question, to: baby, detail: question, by: state.displayAuthor)
            Haptics.success()
        } label: {
            Label(added ? tr("On your list for the doctor", "في قائمة أسئلتك للطبيب") : tr("Ask the doctor about this", "اسأل الطبيب عن هذا"),
                  systemImage: added ? "checkmark.circle.fill" : "stethoscope")
        }
        .buttonStyle(SoftButtonStyle(tint: added ? Palette.sage : Palette.ink))
        .animation(.snappy, value: added)
    }
}
