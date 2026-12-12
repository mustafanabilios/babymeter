import SwiftUI

// Teething: the 20 baby teeth drawn like a soft charcoal sketch on paper. Teeth that have
// come through are white and inked; the ones still under the gum are soft pink buds; the
// ones most likely to come next glow warmly. Tap any tooth to save the day it came through.

/// Ink and paper for the sketch, light and dark.
enum TeethInk {
    static let graphite = Color(light: 0x2E3A58, dark: 0xF0EAF2)
    static let paper = Color(light: 0xFCF8F1, dark: 0x1B2242)
    static let gum = Color(light: 0xF8D9CE, dark: 0x4B3858)
    static let bud = Color(light: 0xF0C2B4, dark: 0x60476A)
    static let enamel = Color(light: 0xFFFDF8, dark: 0xF7F0E7)
    static let enamelShade = Color(light: 0xF0E5D7, dark: 0xD8CCBE)
    static let glow = Color(light: 0xF2D691, dark: 0xC9A458)
}

enum ToothState {
    case erupted, soon, waiting
}

// MARK: - Tab content

struct TeethingView: View {
    @ObservedObject var baby: Baby

    @State private var editing: PrimaryTooth?
    @State private var pops: [String: Int] = [:]

    private var ageMonths: Double { baby.age.monthsDecimal }

    var body: some View {
        let erupted = baby.eruptedTeeth
        let next = TeethCatalog.likelyNext(erupted: Set(erupted.keys), ageMonths: ageMonths)
        VStack(spacing: 18) {
            summary(erupted).reveal(0)
            chartCard(erupted: Set(erupted.keys), soon: Set(next.map(\.id))).reveal(1)
            if !next.isEmpty { nextCard(next).reveal(2) }
            if !erupted.isEmpty { diary(erupted).reveal(3) }
            comfortCard.reveal(4)
        }
        .sheet(item: $editing) { tooth in
            ToothSheet(baby: baby, tooth: tooth) { added in
                if added { pops[tooth.id, default: 0] += 1 }
            }
        }
    }

    // MARK: Summary

    private func summary(_ erupted: [String: ToothRecord]) -> some View {
        let records = erupted.values.sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
        return HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    RollingNumber(value: erupted.count, font: .serifSize(46), color: Palette.clay)
                    Text(tr("of 20 teeth", "من 20 سنًّا"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.inkSoft)
                }
                if let first = records.first, let date = first.date {
                    Text(tr("First tooth at \(BabyAge.text(birthDate: baby.birth, at: date))",
                            "أول سن بعمر \(BabyAge.text(birthDate: baby.birth, at: date))"))
                        .font(.footnote)
                        .foregroundStyle(Palette.ink)
                    if records.count > 1, let latest = records.last?.date {
                        Text(tr("Latest on \(latest.longText)", "آخرها في \(latest.longText)"))
                            .font(.caption)
                            .foregroundStyle(Palette.inkSoft)
                    }
                } else {
                    Text(tr("No teeth yet — most babies get their first between 6 and 12 months, and some a little earlier or later.",
                            "لا أسنان بعد — يظهر أول سن عند معظم الأطفال بين 6 و12 شهرًا، وعند بعضهم أبكر أو أبطأ قليلًا."))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            ToothProgress(count: erupted.count)
        }
        .card(padding: 18)
    }

    // MARK: Chart

    private func chartCard(erupted: Set<String>, soon: Set<String>) -> some View {
        VStack(spacing: 14) {
            TeethChart(erupted: erupted, soon: soon, pops: pops) { tooth in
                Haptics.tap()
                editing = tooth
            }
            HStack(spacing: 14) {
                legend(.erupted, tr("Came through", "ظهر"))
                legend(.soon, tr("Coming soon", "قريبًا"))
                legend(.waiting, tr("Not yet", "ليس بعد"))
            }
            Text(tr("Tap a tooth to add the day it came through.", "اضغط على أي سن لتضيف يوم ظهوره."))
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 14)
        .background(TeethInk.paper, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
    }

    private func legend(_ state: ToothState, _ title: String) -> some View {
        HStack(spacing: 5) {
            ToothGlyph(kind: .central, state: state, seed: "legend")
                .frame(width: 15, height: 13)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(Palette.inkSoft)
        }
    }

    // MARK: Coming next

    private func nextCard(_ next: [PrimaryTooth]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                BMIconView(icon: .tooth, size: 22, color: Palette.butter)
                Text(tr("Likely next", "غالبًا التالي"))
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
            }
            ForEach(next) { tooth in
                Button {
                    Haptics.tap()
                    editing = tooth
                } label: {
                    HStack(spacing: 12) {
                        ToothGlyph(kind: tooth.kind, state: .soon, seed: tooth.id)
                            .frame(width: 26, height: 24)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tooth.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text("\(tooth.place) · \(tr("usually \(tooth.months.lowerBound)–\(tooth.months.upperBound) months", "عادةً \(tooth.months.lowerBound)–\(tooth.months.upperBound) شهرًا"))")
                                .font(.caption)
                                .foregroundStyle(Palette.inkSoft)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Palette.butter)
                    }
                }
                .buttonStyle(.pressable)
            }
            Text(tr("Drooling and chewing often start weeks before a tooth shows. Signs come and go — that's normal.",
                    "سيلان اللعاب والعضّ يبدآن غالبًا قبل ظهور السن بأسابيع، وتأتي العلامات وتذهب — وهذا طبيعي."))
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 18)
    }

    // MARK: Diary

    private func diary(_ erupted: [String: ToothRecord]) -> some View {
        let rows = erupted.compactMap { id, record in TeethCatalog.tooth(id).map { ($0, record) } }
            .sorted { ($0.1.date ?? .distantPast) > ($1.1.date ?? .distantPast) }
        return VStack(alignment: .leading, spacing: 12) {
            Text(tr("Tooth diary", "يوميات الأسنان"))
                .font(.headline)
                .foregroundStyle(Palette.ink)
            ForEach(Array(rows.enumerated()), id: \.element.0.id) { index, row in
                let tooth = row.0
                let record = row.1
                Button {
                    Haptics.tap()
                    editing = tooth
                } label: {
                    HStack(spacing: 12) {
                        ToothGlyph(kind: tooth.kind, state: .erupted, seed: tooth.id)
                            .frame(width: 26, height: 24)
                            .frame(width: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tooth.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text(tooth.place).font(.caption).foregroundStyle(Palette.inkSoft)
                            if let note = record.note, !note.isEmpty {
                                Text(note).font(.caption).foregroundStyle(Palette.ink.opacity(0.8)).lineLimit(2)
                            }
                        }
                        Spacer(minLength: 0)
                        if let date = record.date {
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(date.longText).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                                Text(BabyAge.text(birthDate: baby.birth, at: date)).font(.caption2).foregroundStyle(Palette.clay)
                            }
                        }
                    }
                }
                .buttonStyle(.pressable)
                if index < rows.count - 1 { Divider().overlay(Palette.hairline) }
            }
        }
        .card(padding: 18)
    }

    // MARK: Comfort

    private var comfortCard: some View {
        let helps = NormalGuide.article(id: "teething")?.helps ?? []
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                BMIconView(icon: .sparkle, size: 22, color: Palette.sage)
                Text(tr("Every baby has their own timetable", "لكل طفل جدوله الخاص"))
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
            }
            Text(tr("Teeth usually come in pairs, bottom front first, but any order is fine. Early or late is rarely a worry.",
                    "تظهر الأسنان غالبًا أزواجًا، والأمامية السفلية أولًا، لكن أي ترتيب لا بأس به. التبكير أو التأخير نادرًا ما يكون مقلقًا."))
                .font(.subheadline)
                .foregroundStyle(Palette.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            if !helps.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("For sore gums", "لتهدئة اللثة"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.sage)
                    ForEach(Array(helps.enumerated()), id: \.offset) { _, help in
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(Palette.sage).frame(width: 5, height: 5).padding(.top, 7)
                            Text(help.text).font(.subheadline).foregroundStyle(Palette.ink)
                        }
                    }
                }
                .padding(.top, 2)
            }
            Text(tr("Check with your doctor or dentist if there are no teeth by 18 months.",
                    "استشر الطبيب أو طبيب الأسنان إذا لم يظهر أي سن حتى عمر 18 شهرًا."))
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
                .padding(.top, 2)
        }
        .card(padding: 18)
    }
}

/// Twenty little dots, filling as teeth come in.
private struct ToothProgress: View {
    let count: Int

    var body: some View {
        VStack(spacing: 5) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(0..<10, id: \.self) { col in
                        let index = row * 10 + col
                        Circle()
                            .fill(index < count ? Palette.clay : Palette.sunken)
                            .frame(width: 7, height: 7)
                            .scaleEffect(index < count ? 1 : 0.8)
                    }
                }
            }
        }
        .animation(Motion.bouncy, value: count)
        .accessibilityHidden(true)
    }
}

// MARK: - Chart

struct TeethChart: View {
    let erupted: Set<String>
    let soon: Set<String>
    let pops: [String: Int]
    let onTap: (PrimaryTooth) -> Void

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / TeethLayout.canvas.width
            ZStack(alignment: .topLeading) {
                GumsLayer(scale: scale).equatable()
                ForEach([Jaw.upper, Jaw.lower], id: \.self) { jaw in
                    if let point = TeethLayout.labelPositions[jaw] {
                        Text(jaw == .upper ? tr("top", "فوق") : tr("bottom", "تحت"))
                            .font(.system(size: 15 * scale, weight: .regular, design: .serif).italic())
                            .foregroundStyle(TeethInk.graphite.opacity(0.4))
                            .position(x: point.x * scale, y: point.y * scale)
                            .accessibilityHidden(true)
                    }
                }
                ForEach(TeethCatalog.all) { tooth in
                    if let place = TeethLayout.placements[tooth.id] {
                        ToothButton(tooth: tooth, place: place, scale: scale,
                                    state: erupted.contains(tooth.id) ? .erupted : (soon.contains(tooth.id) ? .soon : .waiting),
                                    pop: pops[tooth.id, default: 0]) { onTap(tooth) }
                            .position(x: place.center.x * scale, y: place.center.y * scale)
                    }
                }
            }
        }
        .aspectRatio(TeethLayout.canvas.width / TeethLayout.canvas.height, contentMode: .fit)
        // A mouth doesn't mirror in Arabic: the baby's right stays on your left.
        .environment(\.layoutDirection, .leftToRight)
    }
}

private struct ToothButton: View {
    let tooth: PrimaryTooth
    let place: ToothPlacement
    let scale: CGFloat
    let state: ToothState
    let pop: Int
    let action: () -> Void

    var body: some View {
        let w = place.size.width * scale
        let h = place.size.height * scale
        let hit = max(w, h) + 10
        Button(action: action) {
            ToothGlyph(kind: tooth.kind, state: state, seed: tooth.id)
                .frame(width: w, height: h)
                .rotationEffect(.radians(place.angle))
                .frame(width: hit, height: hit)
                .contentShape(Circle())
        }
        .buttonStyle(.pressable)
        .keyframeAnimator(initialValue: 1.0, trigger: pop) { content, value in
            content.scaleEffect(value)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(0.55, duration: 0.12)
                SpringKeyframe(1.25, duration: 0.24, spring: .bouncy)
                SpringKeyframe(1.0, duration: 0.4, spring: .smooth)
            }
        }
        .animation(Motion.gentle, value: state)
        .accessibilityLabel("\(tooth.name), \(tooth.place)")
        .accessibilityValue(state == .erupted ? tr("Came through", "ظهر") : tr("Not yet", "ليس بعد"))
    }
}

/// The paper grain and the two gums, drawn once.
private struct GumsLayer: View, Equatable {
    let scale: CGFloat

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: scale, y: scale)
            var rng = PosterRandom(state: 42)
            let canvas = TeethLayout.canvas
            for _ in 0..<900 {
                let x = CGFloat.random(in: 0...canvas.width, using: &rng)
                let y = CGFloat.random(in: 0...canvas.height, using: &rng)
                let alpha = Double.random(in: 0.02...0.06, using: &rng)
                context.fill(Path(CGRect(x: x, y: y, width: 0.6, height: 0.6)), with: .color(TeethInk.graphite.opacity(alpha)))
            }
            let style = StrokeStyle(lineWidth: TeethLayout.gumWidth, lineCap: .round, lineJoin: .round)
            for gum in TeethLayout.gums {
                context.stroke(gum, with: .color(TeethInk.gum), style: style)
                let outline = gum.strokedPath(style)
                // A soft charcoal smudge, then a few light, slightly offset pencil passes.
                context.drawLayer { layer in
                    layer.addFilter(.blur(radius: 1.8))
                    layer.stroke(outline, with: .color(TeethInk.graphite.opacity(0.12)), lineWidth: 2.6)
                }
                for (width, alpha) in [(1.0, 0.32), (0.7, 0.2), (0.5, 0.14)] {
                    let shift = CGAffineTransform(translationX: CGFloat.random(in: -0.7...0.7, using: &rng),
                                                  y: CGFloat.random(in: -0.7...0.7, using: &rng))
                    context.stroke(outline.applying(shift), with: .color(TeethInk.graphite.opacity(alpha)),
                                   style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - One tooth

/// A tooth drawn in charcoal: white and inked once it's through, a soft bud before.
struct ToothGlyph: View {
    let kind: ToothKind
    let state: ToothState
    let seed: String

    private struct Pass {
        let dx: CGFloat, dy: CGFloat, rotation: Double, scale: CGFloat, width: CGFloat, alpha: Double
    }

    private var passes: [Pass] {
        var hash: UInt64 = 1469598103934665603
        for byte in seed.utf8 { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
        var rng = PosterRandom(state: hash)
        let strokes: [(CGFloat, Double)] = [(1.35, 0.62), (0.95, 0.42), (0.7, 0.3), (0.5, 0.22)]
        return strokes.map { width, alpha in
            Pass(dx: CGFloat.random(in: -0.55...0.55, using: &rng), dy: CGFloat.random(in: -0.55...0.55, using: &rng),
                 rotation: Double.random(in: -1.4...1.4, using: &rng), scale: CGFloat.random(in: 0.975...1.025, using: &rng),
                 width: width, alpha: alpha)
        }
    }

    var body: some View {
        ZStack {
            switch state {
            case .erupted:
                ToothShape(kind: kind)
                    .stroke(TeethInk.graphite.opacity(0.1), lineWidth: 4)
                    .blur(radius: 1.2)
                ToothShape(kind: kind)
                    .fill(RadialGradient(colors: [TeethInk.enamel, TeethInk.enamelShade],
                                         center: UnitPoint(x: 0.32, y: 0.28), startRadius: 0.5, endRadius: 28))
                HatchShape()
                    .stroke(TeethInk.graphite.opacity(0.14), lineWidth: 0.55)
                    .mask {
                        ToothShape(kind: kind)
                            .fill(LinearGradient(stops: [.init(color: .clear, location: 0.45), .init(color: .black, location: 1)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                ForEach(Array(passes.enumerated()), id: \.offset) { _, pass in
                    ToothShape(kind: kind)
                        .stroke(TeethInk.graphite.opacity(pass.alpha),
                                style: StrokeStyle(lineWidth: pass.width, lineCap: .round, lineJoin: .round))
                        .scaleEffect(pass.scale)
                        .rotationEffect(.degrees(pass.rotation))
                        .offset(x: pass.dx, y: pass.dy)
                }
                ToothDetailShape(kind: kind)
                    .stroke(TeethInk.graphite.opacity(0.42), style: StrokeStyle(lineWidth: 0.85, lineCap: .round, lineJoin: .round))
                    .transition(.opacity)
            case .soon, .waiting:
                if state == .soon {
                    ToothShape(kind: kind)
                        .fill(TeethInk.glow)
                        .scaleEffect(1.55)
                        .blur(radius: 5)
                        .phaseAnimator([0.35, 0.9]) { content, phase in
                            content.opacity(phase)
                        } animation: { _ in .easeInOut(duration: 1.6) }
                }
                ToothShape(kind: kind)
                    .fill(TeethInk.bud)
                    .scaleEffect(0.9)
                ToothShape(kind: kind)
                    .stroke(TeethInk.graphite.opacity(0.3), style: StrokeStyle(lineWidth: 0.9, dash: [2, 2.4]))
                    .scaleEffect(0.9)
            }
        }
    }
}

// MARK: - Sheet: the day a tooth came through

struct ToothSheet: View {
    @ObservedObject var baby: Baby
    let tooth: PrimaryTooth
    let onDone: (Bool) -> Void

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date.now
    @State private var note = ""
    @State private var loaded = false

    private var record: ToothRecord? { baby.eruptedTeeth[tooth.id] }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ZStack {
                        ToothShape(kind: tooth.kind)
                            .fill(TeethInk.glow.opacity(0.45))
                            .frame(width: 92, height: 86)
                            .scaleEffect(1.5)
                            .blur(radius: 16)
                        ToothGlyph(kind: tooth.kind, state: .erupted, seed: tooth.id)
                            .frame(width: 92, height: 86)
                    }
                    .padding(.top, 14)
                    .reveal(0)

                    VStack(spacing: 4) {
                        Text(tooth.name)
                            .font(.serifSize(26))
                            .foregroundStyle(Palette.ink)
                        Text(tooth.place)
                            .font(.subheadline)
                            .foregroundStyle(Palette.inkSoft)
                        Label(tooth.usualText, systemImage: "calendar")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.butter)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Palette.butterSoft, in: Capsule())
                            .padding(.top, 6)
                    }
                    .multilineTextAlignment(.center)
                    .reveal(1)

                    VStack(spacing: 12) {
                        DatePicker(tr("Came through on", "ظهر في"), selection: $date,
                                   in: min(baby.birth, .now)...Date.now, displayedComponents: .date)
                        Divider().overlay(Palette.hairline)
                        TextField(tr("A note (optional) — a fussy night, a first bite…", "ملاحظة (اختياري) — ليلة متعبة، أول عضّة…"),
                                  text: $note, axis: .vertical)
                            .lineLimit(1...4)
                    }
                    .card(padding: 16)
                    .reveal(2)

                    Text(tr("\(baby.displayName) was \(BabyAge.text(birthDate: baby.birth, at: date))",
                            "كان عمر \(baby.displayName) \(BabyAge.text(birthDate: baby.birth, at: date))"))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)

                    if let record {
                        Button(role: .destructive) {
                            Persistence.shared.delete(record)
                            baby.objectWillChange.send()
                            Haptics.tap()
                            onDone(false)
                            dismiss()
                        } label: {
                            Text(tr("Not through yet — remove the date", "لم يظهر بعد — احذف التاريخ"))
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(record == nil ? tr("Save", "حفظ") : tr("Update", "تحديث")) { save() }
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let record {
                    date = record.date ?? .now
                    note = record.note ?? ""
                }
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        let p = Persistence.shared
        let isNew = record == nil
        let r = record ?? p.make(ToothRecord.self, for: baby)
        if isNew {
            r.uuid = UUID()
            r.createdAt = .now
            r.createdBy = state.displayAuthor
            r.toothID = tooth.id
            r.baby = baby
        }
        r.date = date
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        r.note = trimmed.isEmpty ? nil : trimmed

        let count = baby.eruptedTeeth.count
        var filledFirstsPage = false
        if isNew && count == 1 && !baby.firstList.contains(where: { $0.kind == "tooth" }) {
            // The very first tooth also fills its page in the Firsts Book.
            let first = p.make(FirstMoment.self, for: baby)
            first.uuid = UUID()
            first.createdAt = .now
            first.createdBy = state.displayAuthor
            first.kind = "tooth"
            first.date = date
            first.note = tooth.name
            first.baby = baby
            filledFirstsPage = true
        }
        p.save()
        baby.objectWillChange.send()
        Haptics.success()

        if isNew {
            let age = BabyAge.text(birthDate: baby.birth, at: date)
            if count == 1 {
                Celebrations.shared.celebrate(
                    tr("\(baby.displayName)'s first tooth!", "أول سن لـ\(baby.displayName)!"),
                    subtitle: filledFirstsPage
                        ? tr("At \(age). It's on the chart and in the Firsts Book.", "بعمر \(age). أُضيف إلى المخطط وإلى كتاب الأوائل.")
                        : tr("At \(age). Saved on the teeth chart.", "بعمر \(age). حُفظ في مخطط الأسنان."),
                    icon: .tooth, big: true, delay: 0.45)
            } else if count == TeethCatalog.all.count {
                Celebrations.shared.celebrate(
                    tr("All 20 baby teeth!", "اكتملت الأسنان العشرون!"),
                    subtitle: tr("A full little smile for \(baby.displayName).", "ابتسامة كاملة لـ\(baby.displayName)."),
                    icon: .tooth, big: true, delay: 0.45)
            } else {
                Celebrations.shared.celebrate(
                    tr("Tooth number \(count)!", "السن رقم \(count)!"),
                    subtitle: "\(tooth.name) · \(age)",
                    icon: .tooth, delay: 0.45)
            }
        }
        onDone(isNew)
        dismiss()
    }
}
