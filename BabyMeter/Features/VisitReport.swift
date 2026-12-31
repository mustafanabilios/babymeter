import SwiftUI

/// A one-page report for the pediatrician, drawn in SwiftUI and saved as a PDF to share or print.
@MainActor
enum VisitReport {
    static func pdf(for baby: Baby, author: String) -> URL? {
        let page = VisitReportPage(baby: baby, author: author)
            .frame(width: 595, height: 842)
            .environment(\.layoutDirection, L10n.isArabic ? .rightToLeft : .leftToRight)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: page)
        let safeName = baby.displayName.components(separatedBy: CharacterSet.alphanumerics.inverted).joined()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(safeName.isEmpty ? "Baby" : safeName) visit report \(Date.now.formatted(.iso8601.year().month().day())).pdf")
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            ctx.beginPDFPage(nil)
            draw(ctx)
            ctx.endPDFPage()
            ctx.closePDF()
            ok = true
        }
        return ok ? url : nil
    }
}

private struct VisitReportPage: View {
    let baby: Baby
    let author: String

    private var age: BabyAge { baby.age }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 14) {
                    growth
                    basics
                    teeth
                    if !baby.foodList.isEmpty { foods }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                VStack(alignment: .leading, spacing: 14) {
                    skills
                    sick
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            questions
            Spacer(minLength: 0)
            Text(tr("Prepared by \(author) with BabyMeter. Notes from parents, not a diagnosis. Growth percentiles from WHO standards; skills from the CDC checklists.",
                    "أعدّه \(author) بتطبيق BabyMeter. ملاحظات من الأهل وليست تشخيصًا. نسب النمو من معايير منظمة الصحة العالمية، والمهارات من قوائم CDC."))
                .font(.system(size: 7.5))
                .foregroundStyle(Color(white: 0.45))
        }
        .padding(28)
        .frame(width: 595, height: 842, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(Color(red: 0.13, green: 0.19, blue: 0.31))
    }

    /// Arabic lines that begin with a bullet, a number or a date must still run from the right.
    private func line(_ s: String) -> String { L10n.isArabic ? "\u{200F}" + s : s }

    // MARK: Blocks

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("Visit notes: \(baby.displayName)", "ملاحظات الزيارة: \(baby.displayName)"))
                    .font(.serifSize(22, weight: .bold))
                Spacer()
                Text(Date.now.formatted(date: .long, time: .omitted)).font(.system(size: 9)).foregroundStyle(Color(white: 0.4))
            }
            Text(facts.joined(separator: "  ·  ")).font(.system(size: 9.5))
            Rectangle().fill(Color(red: 0.73, green: 0.33, blue: 0.21)).frame(height: 1.5).padding(.top, 4)
        }
    }

    private var facts: [String] {
        var out = [tr("Born \(baby.birth.formatted(date: .abbreviated, time: .omitted))", "الولادة \(baby.birth.formatted(date: .abbreviated, time: .omitted))"),
                   tr("Age \(age.text)", "العمر \(age.text)")]
        if age.usesCorrectedAge { out.append(tr("Corrected \(age.correctedText)", "المصحّح \(age.correctedText)")) }
        if baby.weeksAtBirth != 40 { out.append(tr("Born at \(baby.weeksAtBirth) weeks", "وُلد بالأسبوع \(baby.weeksAtBirth)")) }
        out.append(baby.isGirl ? tr("Girl", "بنت") : tr("Boy", "ولد"))
        return out
    }

    private func block<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased()).font(.system(size: 8.5, weight: .bold)).tracking(L10n.isArabic ? 0 : 0.8)
                .foregroundStyle(Color(red: 0.73, green: 0.33, blue: 0.21))
            content().font(.system(size: 9.5))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(red: 0.98, green: 0.96, blue: 0.93), in: RoundedRectangle(cornerRadius: 8))
    }

    private var growth: some View {
        block(tr("Growth", "النمو")) {
            if let g = baby.growthList.last, let date = g.date {
                Text(tr("Measured \(date.formatted(date: .abbreviated, time: .omitted))", "قيس في \(date.formatted(date: .abbreviated, time: .omitted))"))
                    .foregroundStyle(Color(white: 0.4))
                ForEach(GrowthMeasure.allCases) { m in
                    let v = m == .weight ? g.weightKg : (m == .length ? g.lengthCm : g.headCm)
                    let unit = m == .weight ? tr("kg", "كغ") : tr("cm", "سم")
                    if v > 0 {
                        let p = baby.percentile(v, m, on: date).map { Int($0.rounded()) }
                        let place: String = p.map { "  ·  " + tr("\(WHOGrowth.ordinal($0)) percentile", "المئين \($0)") } ?? ""
                        Text("\(m.title.text): \(String(format: "%.1f", v)) \(unit)" + place)
                    }
                }
                if age.usesCorrectedAge {
                    Text(tr("Percentiles at corrected age.", "المئينات على العمر المصحّح.")).foregroundStyle(Color(white: 0.4))
                }
                if baby.growthList.count > 1, let first = baby.growthList.first, first.weightKg > 0, g.weightKg > 0, let d0 = first.date {
                    let days = max(1, date.timeIntervalSince(d0) / 86400)
                    Text(tr("Since \(d0.formatted(date: .abbreviated, time: .omitted)): \(Int(((g.weightKg - first.weightKg) * 1000 / days).rounded())) g a day",
                            "منذ \(d0.formatted(date: .abbreviated, time: .omitted)): \(Int(((g.weightKg - first.weightKg) * 1000 / days).rounded())) غ يوميًا"))
                }
            } else {
                Text(tr("No measurements saved.", "لا قياسات محفوظة.")).foregroundStyle(Color(white: 0.5))
            }
        }
    }

    private var basics: some View {
        let since = Date.now.addingTimeInterval(-7 * 86400)
        let logs = baby.logList.filter { ($0.start ?? .distantPast) >= since }
        // Averaged over the days that were logged: two days of notes divided by seven would look like a baby who hardly eats.
        let days = max(1, Set(logs.compactMap { $0.start.map(Calendar.current.startOfDay(for:)) }).count)
        func perDay(_ k: CareKind) -> Double { Double(logs.filter { $0.kind == k.rawValue }.count) / Double(days) }
        var slept: TimeInterval = 0
        for log in logs where log.kind == CareKind.sleep.rawValue {
            guard let from = log.start else { continue }
            slept += (log.end ?? from).timeIntervalSince(from)
        }
        let sleep: Double = slept / 3600 / Double(days)
        return block(tr("Last 7 days, per day logged", "آخر 7 أيام، لكل يوم مسجّل")) {
            if logs.isEmpty {
                Text(tr("Feeds, diapers and sleep were not logged.", "لم تُسجّل الرضعات والحفاضات والنوم.")).foregroundStyle(Color(white: 0.5))
            } else {
                Text(tr("Feeds \(fmt(perDay(.feed)))  ·  Wet \(fmt(perDay(.wet)))  ·  Dirty \(fmt(perDay(.dirty)))",
                        "رضعات \(fmt(perDay(.feed)))  ·  مبلل \(fmt(perDay(.wet)))  ·  براز \(fmt(perDay(.dirty)))"))
                Text(tr("Logged on \(Count.days(days)) of 7", "سُجّل في \(Count.days(days)) من 7")).foregroundStyle(Color(white: 0.4))
                if sleep > 0 { Text(tr("Logged sleep \(fmt(sleep)) h", "نوم مسجّل \(fmt(sleep)) ساعة")) }
            }
        }
    }

    private func fmt(_ v: Double) -> String { String(format: v < 10 ? "%.1f" : "%.0f", v) }

    private var teeth: some View {
        block(tr("Teeth", "الأسنان")) {
            let t = baby.eruptedTeeth.values.compactMap(\.date).sorted()
            if let first = t.first {
                Text(tr("\(t.count) of 20. First at \(BabyAge.text(birthDate: baby.birth, at: first)).", "\(t.count) من 20. الأول بعمر \(BabyAge.text(birthDate: baby.birth, at: first))."))
            } else {
                Text(tr("None yet.", "لا أسنان بعد.")).foregroundStyle(Color(white: 0.5))
            }
        }
    }

    private var foods: some View {
        let diary = baby.foodDiary
        let comma = L10n.isArabic ? "، " : ", "
        let since: String = (diary.start ?? .now).formatted(date: .abbreviated, time: .omitted)
        let offered: [String] = Allergen.allCases.filter { diary.status($0) != .new }.map { $0.title.text }
        let allergens: String = offered.isEmpty ? tr("No common allergens yet.", "لا مسببات حساسية شائعة بعد.")
            : tr("Allergens offered: ", "مسببات حساسية قُدّمت: ") + offered.joined(separator: comma)
        let reactions: [String] = diary.reacted.prefix(4).map { r in
            let seen = r.reactions.map { $0.title.text }.joined(separator: comma)
            return "• " + FoodCatalog.name(r.id) + ": " + seen
        }
        return block(tr("Foods", "الأطعمة")) {
            Text(tr("\(diary.tried.count) tried since \(since)", "\(diary.tried.count) منذ \(since)"))
            Text(allergens)
            ForEach(reactions, id: \.self) { Text(line($0)).bold() }
        }
    }

    private var skills: some View {
        block(tr("Skills to discuss", "مهارات للنقاش")) {
            let list = baby.milestonesToDiscuss
            if list.isEmpty {
                Text(tr("None marked \"not yet\" for this age.", "لا مهارات مؤشّر عليها «ليس بعد» لهذا العمر.")).foregroundStyle(Color(white: 0.5))
            } else {
                ForEach(list.prefix(7)) { m in
                    Text(line("• \(m.text.text) (\(tr("by", "بعمر")) \(Milestones.label(m.months)))"))
                }
                if list.count > 7 { Text(tr("and \(list.count - 7) more", "و\(list.count - 7) غيرها")).foregroundStyle(Color(white: 0.45)) }
            }
            let current = Milestones.currentCheckpoint(devMonths: age.developmentalMonths)
            let done = Milestones.items(at: current).filter { baby.answer(for: $0.id) == .yes }.count
            Text(tr("By \(Milestones.label(current)): \(done) of \(Milestones.items(at: current).count) skills marked done.",
                    "بعمر \(Milestones.label(current)): \(done) من \(Milestones.items(at: current).count) مهارات منجزة."))
                .foregroundStyle(Color(white: 0.4))
        }
    }

    private var sick: some View {
        block(tr("Sick days, last 14 days", "أيام المرض، آخر 14 يومًا")) {
            let items = baby.recentHealth(days: 14)
            if items.isEmpty {
                Text(tr("Nothing logged.", "لا شيء مسجّل.")).foregroundStyle(Color(white: 0.5))
            } else {
                let temps = items.filter { $0.healthKind == .temperature }
                if let max = temps.max(by: { $0.amount < $1.amount }) {
                    let readings = Count.make(temps.count, "reading", "readings", "قياس واحد", "قياسان", "قياسات", "قياسًا")
                    Text(line(tr("Highest temperature \(TempUnit.text(max.amount)), \(readings)", "أعلى حرارة \(TempUnit.text(max.amount))، \(readings)")))
                        .bold()
                }
                ForEach(items.filter { $0.healthKind != .temperature }.prefix(9), id: \.objectID) { log in
                    let when: String = (log.start ?? .now).formatted(.dateTime.day().month(.abbreviated).hour().minute())
                    Text(line("• \(when)  \(log.healthTitle)"))
                        .lineLimit(2)
                }
            }
        }
    }

    private var questions: some View {
        block(tr("Our questions", "أسئلتنا")) {
            let open = baby.openQuestions
            if open.isEmpty {
                Text(tr("No questions written down.", "لا أسئلة مكتوبة.")).foregroundStyle(Color(white: 0.5))
            } else {
                ForEach(Array(open.prefix(10).enumerated()), id: \.offset) { i, q in
                    Text(line("\(i + 1). \(q.detail ?? "")")).lineLimit(3)
                }
            }
        }
    }
}
