import CoreData
import SwiftUI

// First tastes: from the first spoon to family food. What to offer next and how to serve it safely at this age,
// one new food at a time, the nine common allergens, and a record the doctor can read.

struct FirstTastesView: View {
    @ObservedObject var baby: Baby
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store

    @State private var opened: Food?
    @State private var reacting: ObjectSheet<CareLog>?
    @State private var group: FoodGroup = .protein
    @State private var adding = false
    @State private var ownName = ""
    @State private var pops = 0
    @State private var savesFirst = false
    @State private var editingFirst: FirstKind?
    @AppStorage private var eczema: Bool
    @AppStorage private var ready: String

    init(baby: Baby) {
        self.baby = baby
        let key = baby.uuid?.uuidString ?? "baby"
        // Kept on this phone only.
        _eczema = AppStorage(wrappedValue: false, "foods.askfirst.\(key)")
        _ready = AppStorage(wrappedValue: "", "foods.ready.\(key)")
    }

    private var months: Double { baby.age.monthsDecimal }

    var body: some View {
        let diary = baby.foodDiary
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        plate(diary).reveal(0)
                        if diary.tried.isEmpty { readiness.reveal(1) }
                        if !diary.reacted.isEmpty { reacted(diary) }
                        if let w = diary.watching() { watchCard(w.record, day: w.day).reveal(1) }
                        if months >= 6 || !diary.tried.isEmpty { ideas(diary).reveal(2) }
                        allergens(diary).reveal(3).id("allergens")
                        library(diary).reveal(4)
                        notYet.id("wait")
                        mealtime
                        Text(FoodCatalog.source.text)
                            .font(.caption)
                            .foregroundStyle(Palette.inkFaint)
                            .id("end")
                    }
                    .padding(Metrics.pad)
                    .padding(.bottom, 30)
                    .readableWidth()
                }
                .task {
                    guard ScreenshotMode.isActive else { return }
                    try? await Task.sleep(for: .seconds(1))
                    if ScreenshotMode.scrollToEnd { proxy.scrollTo("end", anchor: .bottom) }
                    if ScreenshotMode.demoScreen == "food" { opened = FoodCatalog.food("peanut") }
                    if ScreenshotMode.demoScreen == "foodreaction" { reacting = baby.foodList.first.map { ObjectSheet($0) } }
                    if ScreenshotMode.demoScreen == "foodallergens" { proxy.scrollTo("allergens", anchor: .top) }
                    if ScreenshotMode.demoScreen == "foodlist" { proxy.scrollTo("library", anchor: .top) }
                }
            }
            .screenBackground()
            .navigationTitle(tr("First tastes", "أول الأطعمة"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } } }
            .sheet(item: $opened, onDismiss: offerFirst) { food in
                FoodSheet(baby: baby, food: food) { isVeryFirst in
                    pops += 1
                    savesFirst = isVeryFirst && baby.first(kind: "food") == nil
                }
            }
            .sheet(item: $reacting) { ReactionSheet(baby: baby, log: $0.object) }
            .sheet(item: $editingFirst) { FirstEditor(baby: baby, kind: $0, existing: nil) }
            .alert(tr("Another food", "طعام آخر"), isPresented: $adding) {
                TextField(tr("Its name", "اسمه"), text: $ownName)
                Button(tr("Cancel", "إلغاء"), role: .cancel) { ownName = "" }
                Button(tr("Next", "التالي")) {
                    let name = ownName.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
                    ownName = ""
                    if !name.isEmpty { opened = FoodCatalog.food(FoodCatalog.ownPrefix + String(name.prefix(40))) }
                }
            }
        }
    }

    /// The very first taste belongs in the Firsts Book too.
    private func offerFirst() {
        guard savesFirst, let kind = FirstsCatalog.kind(id: "food") else { return }
        savesFirst = false
        editingFirst = kind
    }

    // MARK: The plate

    private func plate(_ diary: FoodDiary) -> some View {
        VStack(spacing: 14) {
            PlateView(foods: diary.list.compactMap { FoodCatalog.food($0.id)?.emoji }, pops: pops)
                .frame(height: 230)
            VStack(spacing: 4) {
                Text(plateTitle(diary.tried.count))
                    .font(.serif(.title2))
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
                if let start = diary.start {
                    Text(tr("Since the first taste at \(BabyAge.text(birthDate: baby.birth, at: start))", "منذ أول لقمة بعمر \(BabyAge.text(birthDate: baby.birth, at: start))"))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func plateTitle(_ n: Int) -> String {
        let name = baby.displayName
        if n == 0 { return tr("\(name)'s plate is waiting", "صحن \(name) بانتظار أول لقمة") }
        let count = Count.make(n, "food", "foods", "طعام واحد", "طعامان", "أطعمة", "طعامًا")
        return tr("\(count) on \(name)'s plate", "\(count) في صحن \(name)")
    }

    private static func list(_ reactions: [FoodReaction]) -> String {
        reactions.map { $0.title.text }.joined(separator: L10n.isArabic ? "، " : ", ")
    }

    // MARK: Ready?

    private var readiness: some View {
        let ticked = Set(ready.split(separator: ",").compactMap { Int($0) })
        let all = ticked.count == FoodCatalog.readiness.count
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: tr("Ready to start?", "هل هو مستعد؟"),
                          subtitle: tr("Most babies are at about 6 months, when they do all of these.", "معظم الأطفال يستعدون حول 6 أشهر، حين يفعلون كل هذا."))
            ForEach(Array(FoodCatalog.readiness.enumerated()), id: \.offset) { i, sign in
                Button {
                    Haptics.tap()
                    var next = ticked
                    if next.remove(i) == nil { next.insert(i) }
                    withAnimation(Motion.fluid) { ready = next.sorted().map(String.init).joined(separator: ",") }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: ticked.contains(i) ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(ticked.contains(i) ? Palette.sage : Palette.inkFaint)
                        Text(sign.text).font(.subheadline).foregroundStyle(Palette.ink)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(ticked.contains(i) ? .isSelected : [])
            }
            Text(readyText(all))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(all && months >= 6 ? Palette.sage : Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if baby.age.usesCorrectedAge {
                Text(tr("\(baby.displayName) was born early, so the right time is different. Decide it with your doctor.",
                        "وُلد \(baby.displayName) مبكرًا، لذلك يختلف الوقت المناسب. قرّره مع طبيبك."))
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
            }
        }
        .card(padding: 20, fill: Palette.sageSoft.opacity(0.7))
    }

    private func readyText(_ all: Bool) -> String {
        if months < 4 { return tr("Not before 4 months. Milk is all your baby needs now.", "ليس قبل 4 أشهر. الحليب هو كل ما يحتاجه طفلك الآن.") }
        if months < 6 { return tr("No rush: about 6 months is the usual time. Thinking of starting sooner? Ask your doctor.", "لا داعي للعجلة: الوقت المعتاد حول 6 أشهر. تفكر بالبدء أبكر؟ اسأل طبيبك.") }
        return all ? tr("Looks ready. Start with one smooth food, once a day, when your baby is calm.", "يبدو مستعدًا. ابدأ بطعام واحد ناعم، مرة في اليوم، حين يكون هادئًا.")
            : tr("Tick what you see. If some are still missing after 6 months, ask your doctor.", "أشّر على ما تراه. وإن بقي بعضها ناقصًا بعد 6 أشهر فاسأل طبيبك.")
    }

    // MARK: Watching a new food

    private func watchCard(_ r: FoodDiary.Record, day: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                FoodBlob(emoji: FoodCatalog.food(r.id)?.emoji ?? "🍽️", tint: Palette.surface, size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Eyebrow(text: tr("New food · day \(day) of \(FoodDiary.watchDays)", "طعام جديد · اليوم \(day) من \(FoodDiary.watchDays)"), tint: Palette.butter)
                    Text(FoodCatalog.name(r.id)).font(.serif(.title3)).foregroundStyle(Palette.ink)
                }
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    ForEach(1...FoodDiary.watchDays, id: \.self) { d in
                        Capsule().fill(d <= day ? Palette.butter : Palette.butter.opacity(0.22)).frame(width: 16, height: 6)
                    }
                }
                .accessibilityHidden(true)
            }
            Text(tr("Keep to foods \(baby.displayName) already knows for now. If something shows up, you'll know which food it was.",
                    "اكتفِ الآن بالأطعمة التي يعرفها \(baby.displayName). فإن ظهر شيء، تعرف أي طعام كان السبب."))
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let taste = entry(r.lastLog) {
                Button { Haptics.tap(); reacting = ObjectSheet(taste) } label: {
                    Label(tr("I noticed something", "لاحظت شيئًا"), systemImage: "exclamationmark.bubble")
                }
                .buttonStyle(SoftButtonStyle(tint: Palette.alert))
            }
        }
        .card(padding: 18, fill: Palette.butterSoft.opacity(0.75))
    }

    private func entry(_ id: NSManagedObjectID) -> CareLog? { baby.foodList.first { $0.objectID == id } }

    private func reacted(_ diary: FoodDiary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(tr("Ask the doctor before offering again", "اسأل الطبيب قبل تقديمها مجددًا"), systemImage: "stethoscope")
                .font(.headline)
                .foregroundStyle(Palette.alert)
            ForEach(diary.reacted, id: \.id) { r in
                Button { if let l = baby.foodList.first(where: { $0.foodID == r.id && !$0.foodReactions.isEmpty }) { reacting = ObjectSheet(l) } } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(FoodCatalog.food(r.id)?.emoji ?? "🍽️")
                        VStack(alignment: .leading, spacing: 1) {
                            Text(FoodCatalog.name(r.id)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text(Self.list(r.reactions)).font(.footnote).foregroundStyle(Palette.inkSoft)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .card(padding: 18, fill: Palette.alertSoft.opacity(0.8))
    }

    // MARK: Next

    @ViewBuilder
    private func ideas(_ diary: FoodDiary) -> some View {
        let list = diary.ideas(askDoctorFirst: eczema)
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: diary.watching() == nil ? tr("Try next", "جرّب بعدها") : tr("After that", "وبعد ذلك"),
                              subtitle: tr("Iron first, then variety. One new food at a time, 3 to 5 days apart.", "الحديد أولًا ثم التنويع. طعام جديد واحد كل مرة، وبين كل طعامين 3 إلى 5 أيام."))
                ForEach(list) { food in
                    Button { Haptics.tap(); opened = food } label: {
                        HStack(spacing: 14) {
                            FoodBlob(emoji: food.emoji, tint: tint(food.group), size: 50)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(food.name.text).font(.headline).foregroundStyle(Palette.ink)
                                Text((months < 9 ? food.first : food.later).text)
                                    .font(.footnote).foregroundStyle(Palette.inkSoft).lineLimit(2)
                                tags(food)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: L10n.isArabic ? "chevron.left" : "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.inkFaint)
                        }
                        .card(padding: 14)
                    }
                    .buttonStyle(.pressable)
                }
            }
        }
    }

    @ViewBuilder
    private func tags(_ food: Food) -> some View {
        if food.iron || food.allergen != nil {
            HStack(spacing: 6) {
                if food.iron { tag(tr("Iron", "حديد"), Palette.clay) }
                if let a = food.allergen { tag(tr("Allergen: \(a.title.en.lowercased())", "مسبب حساسية: \(a.title.ar)"), Palette.lilac) }
            }
        }
    }

    private func tag(_ text: String, _ tint: Color) -> some View {
        Text(text).font(.caption2.weight(.bold)).foregroundStyle(tint)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(tint.opacity(0.13), in: Capsule())
    }

    private func tint(_ g: FoodGroup) -> Color {
        switch g {
        case .protein: Palette.claySoft
        case .vegetable: Palette.sageSoft
        case .fruit: Palette.lilacSoft
        case .grain: Palette.butterSoft
        case .dairy: Palette.skySoft
        }
    }

    // MARK: Allergens

    private func allergens(_ diary: FoodDiary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("The nine common allergens", "مسببات الحساسية التسعة"),
                          subtitle: tr("Offer them along with other foods, not later. Waiting doesn't prevent allergy.", "قدّمها مع باقي الأطعمة وليس بعدها. التأخير لا يمنع الحساسية."))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(Allergen.allCases) { a in
                    let status = diary.status(a)
                    Button {
                        Haptics.tap()
                        opened = FoodCatalog.all.first { $0.allergen == a }
                    } label: {
                        VStack(spacing: 6) {
                            Text(a.emoji).font(.system(size: 28)).opacity(status == .new ? 0.45 : 1)
                            Text(a.title.text).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                                .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                            Text(allergenLine(a, status, diary)).font(.caption2).foregroundStyle(color(status))
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 98)
                        .padding(.horizontal, 6)
                        .background(ground(status), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityElement(children: .combine)
                }
            }
            Toggle(isOn: $eczema.animation()) {
                Text(tr("\(baby.displayName) has severe eczema or an egg allergy", "لدى \(baby.displayName) إكزيما شديدة أو حساسية بيض"))
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
            }
            .tint(Palette.sage)
            Text(eczema
                 ? tr("Ask your doctor when and how to start peanut, before you offer it. A test may come first, and starting early can still protect.",
                      "اسأل طبيبك متى وكيف تبدأ بالفول السوداني قبل تقديمه. قد يلزم فحص أولًا، والبدء المبكر قد يحمي مع ذلك.")
                 : tr("Offer a new one at home, early in the day, when your baby is well. Once it goes fine, keep it on the menu.",
                      "قدّم الجديد منها في البيت، في أول النهار، وطفلك بصحة جيدة. وإذا مرّ بسلام فأبقِه ضمن طعامه."))
                .font(.footnote.weight(eczema ? .semibold : .regular))
                .foregroundStyle(eczema ? Palette.alert : Palette.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func allergenLine(_ a: Allergen, _ s: FoodDiary.Status, _ diary: FoodDiary) -> String {
        switch s {
        case .new: return tr("Not yet", "ليس بعد")
        case .reacted: return tr("Ask first", "اسأل الطبيب")
        case .started, .regular:
            let n = diary.records(of: a).reduce(0) { $0 + $1.count }
            return Count.make(n, "time", "times", "مرة", "مرتان", "مرات", "مرة")
        }
    }

    private func color(_ s: FoodDiary.Status) -> Color {
        switch s {
        case .new: Palette.inkFaint
        case .started: Palette.butter
        case .regular: Palette.sage
        case .reacted: Palette.alert
        }
    }

    private func ground(_ s: FoodDiary.Status) -> Color {
        switch s {
        case .new, .started: Palette.surface.opacity(0.86)
        case .regular: Palette.sageSoft
        case .reacted: Palette.alertSoft
        }
    }

    // MARK: All foods

    private func library(_ diary: FoodDiary) -> some View {
        let own = diary.list.compactMap { $0.id.hasPrefix(FoodCatalog.ownPrefix) ? FoodCatalog.food($0.id) : nil }
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("How to serve it", "كيف تقدّمه"),
                          subtitle: tr("Tap a food for the safe way at this age, and to save the taste.", "اضغط على أي طعام لترى الطريقة الآمنة بهذا العمر، ولتسجّل التجربة."))
                .id("library")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FoodGroup.allCases) { g in
                        Button { Haptics.tap(); withAnimation(Motion.fluid) { group = g } } label: {
                            Text(g.title.text)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(group == g ? Palette.onAccent : Palette.ink)
                                .padding(.horizontal, 14).padding(.vertical, 9)
                                .background(group == g ? Palette.clay : Palette.surface.opacity(0.86), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(group == g ? .isSelected : [])
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                ForEach(FoodCatalog.all.filter { $0.group == group } + own) { food in tile(food, diary.tried[food.id]) }
                Button { Haptics.tap(); adding = true } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "plus").font(.title3.weight(.semibold)).foregroundStyle(Palette.clay).frame(height: 36)
                        Text(tr("Another food", "طعام آخر")).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                    }
                    .frame(maxWidth: .infinity, minHeight: 104)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.clay.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, dash: [5, 5])))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
            }
            if !store.isPremium {
                let left = max(0, FoodLog.freeFoods - diary.countedForPlan)
                Text(tr("The guide and the allergens are free for everyone. The free plan saves \(FoodLog.freeFoods) other foods, \(left) left.",
                        "الدليل ومسببات الحساسية مجانية للجميع. الخطة المجانية تحفظ \(FoodLog.freeFoods) طعامًا غيرها، وبقي \(left)."))
                    .font(.caption)
                    .foregroundStyle(Palette.inkFaint)
            }
        }
    }

    private func tile(_ food: Food, _ record: FoodDiary.Record?) -> some View {
        Button { Haptics.tap(); opened = food } label: {
            VStack(spacing: 8) {
                Text(food.emoji).font(.system(size: 32)).frame(height: 36)
                Text(food.name.text).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                    .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 104)
            .padding(.horizontal, 6)
            .background(record == nil ? Palette.surface.opacity(0.86) : tint(food.group), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
            .overlay(alignment: .topTrailing) {
                if let record {
                    Text(record.reactions.isEmpty ? (record.liking?.emoji ?? "✓") : "⚠️").font(.subheadline).padding(7)
                }
            }
        }
        .buttonStyle(.pressable)
        .accessibilityElement(children: .combine)
    }

    // MARK: Not yet, and at the table

    private var notYet: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: tr("Not yet", "ليس بعد"))
            VStack(spacing: 0) {
                ForEach(FoodCatalog.wait) { w in
                    HStack(alignment: .top, spacing: 12) {
                        Text(w.emoji).font(.title3)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(w.title.text).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text(w.why.text).font(.footnote).foregroundStyle(Palette.inkSoft).fixedSize(horizontal: false, vertical: true)
                            Text(w.until.text).font(.caption.weight(.bold)).foregroundStyle(Palette.alert)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    if w.id != FoodCatalog.wait.last?.id { Divider().overlay(Palette.hairline).padding(.leading, 48) }
                }
            }
            .background(Palette.surface.opacity(0.86), in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
        }
    }

    private var mealtime: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("At the table", "على المائدة")).font(.serif(.title3)).foregroundStyle(Palette.ink)
            ForEach(FoodCatalog.mealtime, id: \.self) { t in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(Palette.sage).frame(width: 6, height: 6)
                    Text(t.text).font(.subheadline).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .card(padding: 20, fill: Palette.sageSoft.opacity(0.7))
    }
}

// MARK: - Pieces

struct FoodBlob: View {
    let emoji: String
    let tint: Color
    var size: CGFloat = 50

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.52))
            .frame(width: size, height: size)
            .background(tint, in: BlobShape())
            .accessibilityHidden(true)
    }
}

/// The baby's plate: every food tried lands on it, the newest in the middle.
struct PlateView: View {
    let foods: [String]
    var pops = 0
    var limit = 19

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(Palette.surface).softShadow(cornerRadius: d / 2, opacity: 0.08, radius: 16, y: 8)
                Circle().strokeBorder(Palette.clay.opacity(0.28), lineWidth: 1.5).padding(d * 0.035)
                Circle().fill(Palette.sunken.opacity(0.55)).padding(d * 0.13)
                Circle().strokeBorder(Palette.hairline, lineWidth: 1).padding(d * 0.13)
                if foods.isEmpty {
                    Text("🥄").font(.system(size: d * 0.24)).rotationEffect(.degrees(-24))
                }
                let shown = Array(foods.prefix(limit).enumerated())
                ForEach(shown, id: \.offset) { i, emoji in
                    let spot = Self.spot(i, count: shown.count)
                    Text(emoji)
                        .font(.system(size: d * Self.size(shown.count) * (i == 0 ? 1.18 : 1)))
                        .offset(x: spot.x * d * 0.33, y: spot.y * d * 0.33)
                        .scaleEffect(i == 0 && pops > 0 ? 1.06 : 1)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: d, height: d)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.5, dampingFraction: 0.6), value: foods)
        }
        .accessibilityHidden(true)
    }

    private static func size(_ n: Int) -> CGFloat { n <= 1 ? 0.3 : n <= 7 ? 0.17 : n <= 12 ? 0.14 : 0.12 }

    /// A sunflower spiral: even spacing for any number.
    private static func spot(_ i: Int, count: Int) -> CGPoint {
        guard count > 1, i > 0 else { return .zero }
        let r = sqrt(Double(i) / Double(count - 1)), a = Double(i) * 2.39996
        return CGPoint(x: cos(a) * r, y: sin(a) * r)
    }
}

// MARK: - One food

struct FoodSheet: View {
    @ObservedObject var baby: Baby
    let food: Food
    /// True when this was the baby's very first taste of anything.
    var onSaved: (Bool) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @State private var date = Date.now
    @State private var saved: Liking?
    @State private var showPlus = false
    @State private var reacting: ObjectSheet<CareLog>?

    private var months: Double { baby.age.monthsDecimal }

    var body: some View {
        let diary = baby.foodDiary
        let record = diary.tried[food.id]
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 16) {
                        FoodBlob(emoji: food.emoji, tint: Palette.claySoft, size: 76)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(food.name.text).font(.serif(.title)).foregroundStyle(Palette.ink)
                            Text(recordLine(record)).font(.footnote).foregroundStyle(Palette.inkSoft)
                        }
                    }
                    if let record, !record.reactions.isEmpty {
                        note(tr("There was a reaction to this food. Ask the doctor before offering it again.", "حدث تفاعل مع هذا الطعام. اسأل الطبيب قبل تقديمه مجددًا."),
                             "stethoscope", Palette.alert, Palette.alertSoft)
                    }
                    if months < 4 {
                        note(tr("Solid foods aren't recommended before 4 months.", "لا يُنصح بالطعام الصلب قبل 4 أشهر."), "exclamationmark.triangle", Palette.alert, Palette.alertSoft)
                    }
                    tasteCard(diary)
                    serve(tr("First tastes, from about 6 months", "أول اللقيمات، من حوالي 6 أشهر"), food.first, now: months < 9)
                    serve(tr("Soft pieces, from about 9 months", "قطع طرية، من حوالي 9 أشهر"), food.later, now: months >= 9)
                    if let care = food.care { note(care.text, "hand.raised.fill", Palette.butter, Palette.butterSoft) }
                    if let a = food.allergen {
                        note(tr("\(a.title.en) is a common allergen. Offer a little the first time, at home, and stay with your baby for the next two hours. Severe eczema or an egg allergy? Ask your doctor before peanut.",
                                "\(a.title.ar) من مسببات الحساسية الشائعة. قدّم القليل أول مرة، في البيت، وابقَ مع طفلك ساعتين بعدها. لديه إكزيما شديدة أو حساسية بيض؟ اسأل طبيبك قبل الفول السوداني."),
                             "allergens", Palette.lilac, Palette.lilacSoft)
                    }
                    history
                    Text(tr("Trouble breathing, a swollen face or tongue, or a limp baby after eating: call your local emergency number.",
                            "صعوبة تنفس أو تورم الوجه أو اللسان أو ارتخاء الطفل بعد الأكل: اتصل برقم الطوارئ المحلي."))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.alert)
                }
                .padding(Metrics.pad)
                .padding(.bottom, 20)
                .readableWidth()
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } } }
            .sheet(item: $reacting) { ReactionSheet(baby: baby, log: $0.object) }
            // Its own sheet: this page opens from the plate, from Today and from search.
            .sheet(isPresented: $showPlus) { PaywallView(reason: .foods) }
        }
    }

    private func recordLine(_ r: FoodDiary.Record?) -> String {
        guard let r else { return tr("Not tried yet", "لم يجرّبه بعد") }
        let n = Count.make(r.count, "time", "times", "مرة واحدة", "مرتان", "مرات", "مرة")
        return tr("Tried \(n), last on \(r.last.shortText)", "جرّبه: \(n)، آخرها \(r.last.shortText)")
    }

    private func tasteCard(_ diary: FoodDiary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(saved == nil ? tr("How did it go?", "كيف كانت؟") : tr("Saved", "حُفظت")).font(.headline).foregroundStyle(Palette.ink)
                Spacer()
                DatePicker("", selection: $date, in: baby.birth...max(baby.birth, Date.now), displayedComponents: .date)
                    .labelsHidden()
                    .disabled(saved != nil)
                    .accessibilityLabel(tr("Day of the taste", "يوم التجربة"))
            }
            HStack(spacing: 10) {
                ForEach(Liking.allCases) { l in
                    Button { save(l, diary) } label: {
                        VStack(spacing: 6) {
                            Text(l.emoji).font(.system(size: 34)).scaleEffect(saved == l ? 1.15 : 1)
                            Text(l.title.text).font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink)
                        }
                        .frame(maxWidth: .infinity, minHeight: 84)
                        .background(saved == l ? Palette.sageSoft : Palette.sunken.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .opacity(saved == nil || saved == l ? 1 : 0.4)
                    }
                    .buttonStyle(.pressable)
                    .allowsHitTesting(saved == nil)
                }
            }
            Text(refused(diary)
                 ? tr("Normal. Many babies need 8 to 10 tries before they accept a food. Offer it again another day.", "أمر طبيعي. كثير من الأطفال يحتاجون 8 إلى 10 محاولات ليتقبلوا طعامًا. قدّمه في يوم آخر.")
                 : tr("One tap saves it for the whole family.", "ضغطة واحدة تحفظها لكل العائلة."))
                .font(.footnote)
                .foregroundStyle(Palette.inkSoft)
        }
        .card(padding: 18)
        .animation(Motion.fluid, value: saved)
    }

    private func refused(_ diary: FoodDiary) -> Bool {
        if let saved { return saved == .notYet }
        return diary.tried[food.id]?.liking == .notYet
    }

    private func save(_ l: Liking, _ diary: FoodDiary) {
        guard saved == nil else { return }
        if FoodLog.needsPlus(food, diary: diary, isPremium: store.isPremium) { showPlus = true; return }
        let veryFirst = diary.tried.isEmpty
        // Today keeps the hour; another day is saved at noon, so it never slips to the day before.
        let at = Calendar.current.isDateInToday(date) ? Date.now : (Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date)
        FoodLog.add(food, l, at: at, to: baby, by: state.displayAuthor)
        Haptics.success()
        saved = l
        onSaved(veryFirst)
    }

    private func serve(_ title: String, _ how: LText, now: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.footnote.weight(.bold)).foregroundStyle(now ? Palette.sage : Palette.inkSoft)
                Spacer(minLength: 0)
                if now { Text(tr("Now", "الآن")).font(.caption2.weight(.bold)).foregroundStyle(Palette.onAccent).padding(.horizontal, 8).padding(.vertical, 3).background(Palette.sage, in: Capsule()) }
            }
            Text(how.text).font(.body).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 16, fill: now ? Palette.sageSoft.opacity(0.8) : Palette.surface)
    }

    private func note(_ text: String, _ symbol: String, _ tint: Color, _ soft: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(text).font(.subheadline).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(soft.opacity(0.85), in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
    }

    private func who(_ log: CareLog) -> String {
        let seen: [String] = log.foodReactions.map { $0.title.text }
        let author: String = log.createdBy.map(FamilyNames.shown) ?? ""
        return ([author] + seen).filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder
    private var history: some View {
        let logs = baby.foodList.filter { $0.foodID == food.id }
        if !logs.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("Tastes", "التجارب")).font(.headline).foregroundStyle(Palette.ink)
                ForEach(logs.prefix(12), id: \.objectID) { log in
                    HStack(spacing: 10) {
                        Text(log.liking?.emoji ?? "•")
                        VStack(alignment: .leading, spacing: 1) {
                            Text((log.start ?? .now).longText).font(.subheadline).foregroundStyle(Palette.ink)
                            Text(who(log)).font(.caption).foregroundStyle(log.foodReactions.isEmpty ? Palette.inkFaint : Palette.alert)
                        }
                        Spacer(minLength: 0)
                        Menu {
                            Button(tr("I noticed something", "لاحظت شيئًا"), systemImage: "exclamationmark.bubble") { reacting = ObjectSheet(log) }
                            Button(tr("Delete", "حذف"), systemImage: "trash", role: .destructive) { FoodLog.delete(log, of: baby) }
                        } label: {
                            Image(systemName: "ellipsis").foregroundStyle(Palette.inkSoft).frame(width: 40, height: 40).contentShape(Rectangle())
                        }
                        .accessibilityLabel(tr("Options", "خيارات"))
                    }
                }
            }
            .card(padding: 16)
        }
    }
}

// MARK: - Something showed up

struct ReactionSheet: View {
    @ObservedObject var baby: Baby
    @ObservedObject var log: CareLog
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Set<FoodReaction> = []

    var body: some View {
        let advice = ReactionAdvice.level(picked)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(tr("What did you see after \(FoodCatalog.name(log.foodID))?", "ماذا لاحظت بعد \(FoodCatalog.name(log.foodID))؟"))
                        .font(.serif(.title2)).foregroundStyle(Palette.ink)
                    ForEach(FoodReaction.allCases) { r in
                        let on = picked.contains(r)
                        Button {
                            Haptics.tap()
                            withAnimation(Motion.fluid) { if picked.remove(r) == nil { picked.insert(r) } }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(on ? Palette.alert : Palette.inkFaint)
                                Text(r.title.text).font(.body).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(14)
                            .background(on ? Palette.alertSoft : Palette.surface.opacity(0.86), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                    if let text = advice.text {
                        VStack(alignment: .leading, spacing: 12) {
                            Label(text.text, systemImage: advice == .emergency ? "phone.fill" : "stethoscope")
                                .font(advice == .emergency ? .headline : .subheadline.weight(.semibold))
                                .foregroundStyle(Palette.alert)
                                .fixedSize(horizontal: false, vertical: true)
                            AskDoctorButton(baby: baby, question: question)
                        }
                        .card(padding: 16, fill: Palette.alertSoft)
                        .transition(.opacity)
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
                    Button(tr("Save", "حفظ")) { FoodLog.set(picked, on: log, of: baby); dismiss() }
                }
            }
        }
        .onAppear { picked = ScreenshotMode.demoScreen == "foodreaction" ? [.hives, .vomiting] : Set(log.foodReactions) }
    }

    private var question: String {
        let name = FoodCatalog.name(log.foodID)
        return tr("There was a reaction after \(name). What was it, and can we offer it again?", "حدث تفاعل بعد \(name). ما سببه، وهل نقدّمه مجددًا؟")
    }
}

// MARK: - On Today

struct FirstTastesCard: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state

    var body: some View {
        let diary = baby.foodDiary
        Button { Haptics.tap(); state.showFoods = true } label: {
            HStack(spacing: 16) {
                PlateView(foods: diary.list.compactMap { FoodCatalog.food($0.id)?.emoji }, limit: 7)
                    .frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: 5) {
                    Eyebrow(text: tr("First tastes", "أول الأطعمة"), tint: Palette.clay)
                    Text(title(diary)).font(.serif(.title3)).foregroundStyle(Palette.ink)
                    Text(line(diary)).font(.footnote).foregroundStyle(Palette.inkSoft).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: L10n.isArabic ? "chevron.left" : "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.inkFaint)
            }
            .card(padding: 16)
        }
        .buttonStyle(.pressable)
    }

    private func title(_ d: FoodDiary) -> String {
        if d.tried.isEmpty {
            return baby.age.monthsDecimal < 6 ? tr("Solid food is coming up", "الطعام الصلب يقترب") : tr("Time for the first spoon?", "حان وقت أول ملعقة؟")
        }
        if let w = d.watching() { return tr("\(FoodCatalog.name(w.record.id)): day \(w.day) of \(FoodDiary.watchDays)", "\(FoodCatalog.name(w.record.id)): اليوم \(w.day) من \(FoodDiary.watchDays)") }
        return Count.make(d.tried.count, "food so far", "foods so far", "طعام واحد حتى الآن", "طعامان حتى الآن", "أطعمة حتى الآن", "طعامًا حتى الآن")
    }

    private func line(_ d: FoodDiary) -> String {
        if d.tried.isEmpty { return tr("See the signs of being ready, what to offer and how to serve it safely.", "تعرّف على علامات الاستعداد وماذا تقدّم وكيف تقدّمه بأمان.") }
        if d.watching() != nil { return tr("Keep to known foods while you watch this one.", "اكتفِ بالأطعمة المعروفة بينما تراقب هذا.") }
        let ask = UserDefaults.standard.bool(forKey: "foods.askfirst.\(baby.uuid?.uuidString ?? "baby")")
        guard let next = d.ideas(askDoctorFirst: ask, limit: 1).first else { return tr("Look up how to serve any food at this age.", "اعرف كيف تقدّم أي طعام بهذا العمر.") }
        return tr("Next idea: \(next.name.en.lowercased())", "الفكرة التالية: \(next.name.ar)")
    }
}
