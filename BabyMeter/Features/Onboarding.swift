import SwiftUI
import AuthenticationServices

/// Onboarding is the first promise: "we see you, and we'll make this clear."
/// Each step asks one small thing and gives something back right away.
struct OnboardingFlow: View {
    enum Step: Int, CaseIterable {
        case welcome, role, name, birthday, early, photo, concerns, building, account, reminders, paywall
    }

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: Step = ScreenshotMode.onboardingStep.flatMap(Step.init(rawValue:)) ?? .welcome
    @State private var forward = true

    // Draft
    @State private var babyName = ScreenshotMode.isActive ? ScreenshotMode.sampleName : ""
    @State private var birthDate = ScreenshotMode.isActive ? Calendar.current.date(byAdding: .day, value: -348, to: .now) ?? .now : Date.now
    @State private var bornEarly = false
    @State private var weeks = 34
    @State private var isGirl = true
    @State private var photo: Data? = ScreenshotMode.photos.last
    @State private var concerns: Set<Concern> = ScreenshotMode.isActive ? [.memories, .development] : []
    @State private var role: ParentRole = .mom
    @State private var parentName = ScreenshotMode.isActive ? "Mustafa" : ""

    private var draftAge: BabyAge { BabyAge(birthDate: birthDate, gestationalWeeks: bornEarly ? weeks : 40) }
    private var name: String {
        let n = babyName.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? tr("your baby", "طفلك") : n
    }

    var body: some View {
        ZStack {
            BreathingBackground()
            VStack(spacing: 0) {
                if step != .welcome && step != .building && step != .paywall { header }
                content
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
            }
        }
        .sensoryFeedback(.selection, trigger: step)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            Button { go(back: true) } label: {
                Image(systemName: "chevron.backward")
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                    .frame(width: 40, height: 40)
                    .background(Palette.surface.opacity(0.8), in: Circle())
            }
            .accessibilityLabel(tr("Back", "رجوع"))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.hairline)
                    Capsule().fill(Palette.clay)
                        .frame(width: proxy.size.width * progress)
                        .animation(.smooth, value: step)
                }
            }
            .frame(height: 4)
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, Metrics.pad)
        .padding(.top, 8)
    }

    private var progress: CGFloat {
        CGFloat(step.rawValue) / CGFloat(Step.paywall.rawValue)
    }

    // MARK: Steps

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcome
        case .role: roleStep
        case .name: nameStep
        case .birthday: birthdayStep
        case .early: earlyStep
        case .photo: photoStep
        case .concerns: concernsStep
        case .building: BuildingStep(name: name, age: draftAge, concerns: concerns) { go() }
        case .account: accountStep
        case .reminders: remindersStep
        case .paywall:
            PaywallView(reason: .onboarding, babyName: name, photo: photo, onFinish: finish)
        }
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Spacer()
            HeartbeatMark()
                .frame(width: 220, height: 220)
            Spacer().frame(height: 36)
            VStack(spacing: 14) {
                Text(tr("The first year,\nmade clear.", "السنة الأولى…\nبوضوح وطمأنينة."))
                    .font(.serifSize(38))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.ink)
                Text(tr("What's normal, what's next, and every first worth keeping — for both of you.",
                        "ما الطبيعي، وما القادم، وكل «أول مرة» تستحق أن تُحفظ — لكما معًا."))
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.inkSoft)
                    .padding(.horizontal, 12)
            }
            Spacer()
            Button(tr("Let's begin", "لنبدأ")) { go() }
                .buttonStyle(PrimaryButtonStyle())
            Text(tr("Private by design. Your baby's data stays in your own iCloud.", "خصوصيتك أولًا. بيانات طفلك تبقى في حساب iCloud الخاص بك."))
                .font(.footnote)
                .foregroundStyle(Palette.inkFaint)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
        }
        .padding(Metrics.pad)
        .readableWidth()
    }

    private var roleStep: some View {
        StepScaffold(title: tr("Who's holding the phone?", "من يحمل الهاتف الآن؟"),
                     subtitle: tr("So BabyMeter can talk to you the right way.", "ليخاطبك بيبي ميتر بالطريقة المناسبة."),
                     buttonTitle: tr("Continue", "متابعة"), action: { state.role = role; state.parentName = parentName.trimmingCharacters(in: .whitespaces); go() }) {
            VStack(spacing: 12) {
                ForEach(ParentRole.allCases) { r in
                    Button { role = r } label: {
                        HStack(spacing: 14) {
                            IconBlob(icon: r == .mom ? .social : (r == .dad ? .wave : .smile), tint: role == r ? Palette.clay : Palette.inkSoft, size: 44, drawTrigger: role == r ? 1 : 0)
                            Text(r == .mom ? tr("I'm Mom", "أنا الأم") : (r == .dad ? tr("I'm Dad", "أنا الأب") : tr("I'm a caregiver", "أنا مقدّم رعاية")))
                                .font(.headline)
                                .foregroundStyle(Palette.ink)
                            Spacer()
                            Image(systemName: role == r ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(role == r ? Palette.clay : Palette.hairline)
                        }
                        .card(padding: 14)
                    }
                    .buttonStyle(.plain)
                }
                TextField(tr("Your first name (optional)", "اسمك الأول (اختياري)"), text: $parentName)
                    .textContentType(.givenName)
                    .padding(16)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
                    .padding(.top, 6)
            }
        }
    }

    private var nameStep: some View {
        StepScaffold(title: tr("What's your baby's name?", "ما اسم طفلك؟"),
                     subtitle: tr("A nickname is perfect too.", "يمكنك كتابة اسم الدلع أيضًا."),
                     buttonTitle: tr("Continue", "متابعة"),
                     buttonEnabled: !babyName.trimmingCharacters(in: .whitespaces).isEmpty,
                     action: { go() }) {
            VStack(spacing: 28) {
                TextField(tr("Name", "الاسم"), text: $babyName)
                    .font(.serifSize(34))
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.continue)
                    .padding(.vertical, 18)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
                    .onSubmit { if !babyName.trimmingCharacters(in: .whitespaces).isEmpty { go() } }
                if !babyName.trimmingCharacters(in: .whitespaces).isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill").foregroundStyle(Palette.clay)
                            .symbolEffect(.bounce, value: babyName.count)
                        Text(tr("Hello, \(name).", "أهلًا يا \(name)."))
                            .font(.serif(.title2))
                            .foregroundStyle(Palette.ink)
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.4), value: babyName.isEmpty)
        }
    }

    private var birthdayStep: some View {
        StepScaffold(title: tr("When was \(name) born?", "متى وُلد \(name)؟"),
                     subtitle: nil,
                     buttonTitle: tr("Continue", "متابعة"), action: { go() }) {
            VStack(spacing: 18) {
                DatePicker("", selection: $birthDate, in: (Calendar.current.date(byAdding: .year, value: -4, to: .now) ?? .distantPast)...Date.now, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding(8)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
                VStack(spacing: 6) {
                    Text(draftAge.text)
                        .font(.serif(.title2))
                        .foregroundStyle(Palette.ink)
                        .contentTransition(.numericText())
                    Text(draftAge.days == 0
                         ? tr("Welcome to the world, \(name).", "أهلًا بك في الدنيا يا \(name).")
                         : tr("\(Count.days(draftAge.days + 1)) of loving \(name).", "\(Count.days(draftAge.days + 1)) من الحب مع \(name)."))
                        .font(.subheadline)
                        .foregroundStyle(Palette.inkSoft)
                        .contentTransition(.numericText())
                }
                .animation(.snappy, value: birthDate)
            }
        }
    }

    private var earlyStep: some View {
        StepScaffold(title: tr("Was \(name) born early?", "هل وُلد \(name) قبل موعده؟"),
                     subtitle: tr("For babies born before 37 weeks, doctors use corrected age for milestones until age two. So will we.",
                                  "للأطفال المولودين قبل الأسبوع 37، يعتمد الأطباء «العمر المصحّح» في تقييم المهارات حتى عمر السنتين. وكذلك سنفعل."),
                     buttonTitle: tr("Continue", "متابعة"), action: { go() }) {
            VStack(spacing: 12) {
                choiceRow(title: tr("Born on time (37 weeks or later)", "في موعده (37 أسبوعًا أو أكثر)"), selected: !bornEarly) { bornEarly = false }
                choiceRow(title: tr("Born early", "وُلد مبكرًا"), selected: bornEarly) { bornEarly = true }
                if bornEarly {
                    VStack(spacing: 8) {
                        Stepper(value: $weeks, in: 23...36) {
                            Text(tr("Born at \(weeks) weeks", "وُلد في الأسبوع \(weeks)"))
                                .font(.headline)
                        }
                        if draftAge.usesCorrectedAge {
                            Text(tr("Corrected age: \(draftAge.correctedText)", "العمر المصحّح: \(draftAge.correctedText)"))
                                .font(.subheadline)
                                .foregroundStyle(Palette.sage)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .card()
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.smooth, value: bornEarly)
        }
    }

    private var photoStep: some View {
        StepScaffold(title: tr("A face to go with the name", "وجهٌ يليق بالاسم"),
                     subtitle: tr("This photo lives on your Home Screen widget.", "ستظهر هذه الصورة في ويدجت الشاشة الرئيسية."),
                     buttonTitle: photo == nil ? tr("Add a photo later", "أضف صورة لاحقًا") : tr("Beautiful — continue", "رائع — متابعة"),
                     action: { go() }) {
            VStack(spacing: 26) {
                PhotoPickerButton(data: $photo) {
                    ZStack {
                        if photo != nil {
                            BabyPhoto(data: photo, name: name, key: "onboarding", size: 190)
                                .overlay(Circle().strokeBorder(.white, lineWidth: 6))
                                .shadow(color: Palette.clay.opacity(0.3), radius: 30, y: 14)
                                .transition(.scale.combined(with: .opacity))
                        } else {
                            Circle()
                                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [7, 7]))
                                .foregroundStyle(Palette.clay.opacity(0.5))
                                .background(Circle().fill(Palette.surface.opacity(0.7)))
                                .frame(width: 190, height: 190)
                                .overlay {
                                    VStack(spacing: 8) {
                                        Image(systemName: "camera").font(.largeTitle)
                                        Text(tr("Choose a photo", "اختر صورة")).font(.subheadline.weight(.semibold))
                                    }
                                    .foregroundStyle(Palette.clay)
                                }
                        }
                    }
                    .animation(.spring(duration: 0.5, bounce: 0.3), value: photo != nil)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("\(name) is a…", "\(name)…"))
                        .font(.headline)
                    Picker("", selection: $isGirl) {
                        Text(tr("Girl", "بنت")).tag(true)
                        Text(tr("Boy", "ولد")).tag(false)
                    }
                    .pickerStyle(.segmented)
                    Text(tr("Used for WHO growth charts, which differ for girls and boys.", "نستخدمه لمنحنيات النمو التي تختلف بين البنات والأولاد."))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
                .card()
            }
        }
    }

    private var concernsStep: some View {
        StepScaffold(title: tr("What's on your mind most?", "ما الذي يشغل بالك أكثر؟"),
                     subtitle: tr("Choose any. We'll put these first.", "اختر ما يناسبك، وسنضعه في المقدمة."),
                     buttonTitle: tr("Continue", "متابعة"), action: { state.concerns = Set(concerns.map(\.rawValue)); go() }) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Concern.allCases) { c in
                    let on = concerns.contains(c)
                    Button {
                        if on { concerns.remove(c) } else { concerns.insert(c) }
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            IconBlob(icon: c.icon, tint: on ? Palette.clay : Palette.inkSoft, size: 44, drawTrigger: on ? 1 : 0)
                            Text(c.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Palette.ink)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: 40, alignment: .topLeading)
                        }
                        .padding(14)
                        .background(on ? Palette.claySoft : Palette.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(on ? Palette.clay : Palette.hairline, lineWidth: on ? 1.5 : 0.5))
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: on)
                }
            }
        }
    }

    private var accountStep: some View {
        StepScaffold(title: tr("Keep \(name)'s memories safe", "احفظ ذكريات \(name) بأمان"),
                     subtitle: tr("Sign in to sync across your devices and invite your partner. Everything stays private in your own iCloud.",
                                  "سجّل الدخول لمزامنة أجهزتك ودعوة شريكك. كل شيء يبقى خاصًا في حساب iCloud الخاص بك."),
                     buttonTitle: tr("Not now", "ليس الآن"), buttonIsSecondary: true, action: { go() }) {
            VStack(spacing: 22) {
                HStack(spacing: -18) {
                    Circle().fill(Palette.skySoft).frame(width: 84, height: 84)
                        .overlay(Image(systemName: "person.fill").font(.title).foregroundStyle(Palette.sky))
                    BabyPhoto(data: photo, name: name, key: "onboarding", size: 104)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 4))
                        .zIndex(1)
                    Circle().fill(Palette.sageSoft).frame(width: 84, height: 84)
                        .overlay(Image(systemName: "person.fill").font(.title).foregroundStyle(Palette.sage))
                }
                .padding(.vertical, 10)
                VStack(alignment: .leading, spacing: 12) {
                    benefit("icloud", tr("Automatic, private iCloud backup", "نسخ احتياطي تلقائي وخاص على iCloud"))
                    benefit("person.2", tr("Mom and Dad see the same timeline", "الأم والأب يريان نفس اليوميات"))
                    benefit("iphone.and.arrow.forward", tr("Nothing lost when you change phones", "لا شيء يضيع عند تغيير الهاتف"))
                }
                .card()
                SignInWithAppleButton(.continue) { request in
                    request.requestedScopes = [.fullName]
                } onCompletion: { result in
                    if Account.handle(result, state: state) { go() }
                }
                .signInWithAppleButtonStyle(.black)
                .frame(height: 54)
                .clipShape(Capsule())
            }
        }
    }

    private var remindersStep: some View {
        StepScaffold(title: tr("A gentle note, once a week", "رسالة لطيفة، مرة في الأسبوع"),
                     subtitle: tr("What's new for \(name) this week, and a nudge on month birthdays. Never spam.",
                                  "ما الجديد لدى \(name) هذا الأسبوع، وتذكير في كل شهر يتمّه. بلا إزعاج."),
                     buttonTitle: tr("Turn on reminders", "فعّل التذكيرات"),
                     secondaryTitle: tr("Not now", "ليس الآن"),
                     secondaryAction: { state.remindersOn = false; go() },
                     action: {
                         Task {
                             let granted = await Reminders.requestPermission()
                             state.remindersOn = granted
                             go()
                         }
                     }) {
            let entry = WeeklyGuide.entry(for: BabyAge(birthDate: Calendar.current.date(byAdding: .day, value: 7, to: birthDate) ?? birthDate,
                                                       gestationalWeeks: bornEarly ? weeks : 40))
            VStack(spacing: 10) {
                notificationPreview(title: tr("\(name) is \(Count.weeks(max(1, draftAge.weeks + 1))) old", "عمر \(name) اليوم \(Count.weeks(max(1, draftAge.weeks + 1)))"),
                                    body: entry.title.text, time: tr("9:30 AM", "9:30 ص"))
                notificationPreview(title: tr("\(name) is \(Count.months(draftAge.months + 1)) old today", "عمر \(name) اليوم \(Count.months(draftAge.months + 1))"),
                                    body: tr("Make this month's card 📸", "اصنع بطاقة هذا الشهر 📸"), time: tr("Later", "لاحقًا"))
                    .opacity(0.7)
                    .scaleEffect(0.96)
            }
            .padding(.top, 20)
        }
    }

    // MARK: Pieces

    private func choiceRow(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.headline).foregroundStyle(Palette.ink)
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Palette.clay : Palette.hairline)
            }
            .card(padding: 16)
        }
        .buttonStyle(.plain)
    }

    private func benefit(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Palette.clay).frame(width: 26)
            Text(text).font(.subheadline).foregroundStyle(Palette.ink)
        }
    }

    private func notificationPreview(title: String, body: String, time: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image("baby_app_icon_1024")
                .resizable()
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("BabyMeter").font(.footnote.weight(.semibold))
                    Spacer()
                    Text(time).font(.caption).foregroundStyle(Palette.inkFaint)
                }
                Text(title).font(.subheadline.weight(.semibold))
                Text(body).font(.subheadline).foregroundStyle(Palette.inkSoft)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .foregroundStyle(Palette.ink)
    }

    // MARK: Navigation

    private func go(back: Bool = false) {
        forward = !back
        let next = step.rawValue + (back ? -1 : 1)
        guard let target = Step(rawValue: next) else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) { step = target }
    }

    private func finish() {
        let persistence = Persistence.shared
        let baby = persistence.newBaby()
        baby.name = babyName.trimmingCharacters(in: .whitespacesAndNewlines)
        baby.birthDate = birthDate
        baby.sex = isGirl ? "girl" : "boy"
        baby.gestationalWeeks = Int16(bornEarly ? weeks : 40)
        baby.photo = photo
        persistence.save()
        state.selectedBabyURI = baby.objectID.uriRepresentation().absoluteString
        state.hasOnboarded = true
        Task {
            await Reminders.reschedule(for: baby, enabled: state.remindersOn)
            WidgetBridge.update(baby: baby, isPremium: store.isPremium)
        }
    }
}

// MARK: - Scaffold

private struct StepScaffold<Content: View>: View {
    let title: String
    let subtitle: String?
    let buttonTitle: String
    var buttonEnabled: Bool = true
    var buttonIsSecondary: Bool = false
    var secondaryTitle: String? = nil
    var secondaryAction: (() -> Void)? = nil
    let action: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(title)
                            .font(.serifSize(32))
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if let subtitle {
                            Text(subtitle)
                                .font(.body)
                                .foregroundStyle(Palette.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    content()
                }
                .padding(.horizontal, Metrics.pad)
                .padding(.top, 24)
                .padding(.bottom, 20)
            }
            .scrollDismissesKeyboard(.interactively)
            VStack(spacing: 10) {
                if buttonIsSecondary {
                    Button(buttonTitle, action: action).buttonStyle(SoftButtonStyle())
                } else {
                    Button(buttonTitle, action: action)
                        .buttonStyle(PrimaryButtonStyle(tint: buttonEnabled ? Palette.clay : Palette.inkFaint))
                        .disabled(!buttonEnabled)
                }
                if let secondaryTitle, let secondaryAction {
                    Button(secondaryTitle, action: secondaryAction)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.inkSoft)
                        .padding(.vertical, 6)
                }
            }
            .padding(.horizontal, Metrics.pad)
            .padding(.bottom, 12)
        }
        .readableWidth()
    }
}

// MARK: - Building the plan

private struct BuildingStep: View {
    let name: String
    let age: BabyAge
    let concerns: Set<Concern>
    let onDone: () -> Void

    @State private var shown = 0
    @State private var progress: Double = 0

    private var lines: [String] {
        let checkpoint = Milestones.currentCheckpoint(devMonths: age.developmentalMonths)
        let count = Milestones.items(at: checkpoint).count
        let normals = NormalGuide.articles.filter { $0.ages.contains(age.developmentalMonths) }.count
        var result = [
            age.usesCorrectedAge ? tr("Using corrected age: \(age.correctedText)", "اعتماد العمر المصحّح: \(age.correctedText)")
                                 : tr("\(name) is \(age.text) old", "عمر \(name): \(age.text)"),
            tr("\(count) milestones to watch for \(Milestones.label(checkpoint))", "\(count) مهارة نتابعها حتى \(Milestones.label(checkpoint))"),
            tr("\(normals) \"is this normal?\" answers for this age", "\(normals) إجابة لسؤال «هل هذا طبيعي؟» لهذا العمر"),
            tr("\(name)'s Firsts Book is ready", "كتاب «أوائل» \(name) جاهز"),
        ]
        if concerns.contains(.growth) { result.insert(tr("WHO growth charts set up", "منحنيات نمو منظمة الصحة العالمية جاهزة"), at: 2) }
        return result
    }

    var body: some View {
        VStack(spacing: 34) {
            Spacer()
            ZStack {
                ProgressRing(progress: progress, lineWidth: 8, tint: Palette.clay)
                    .frame(width: 120, height: 120)
                Text("\(Int(progress * 100))%")
                    .font(.serif(.title2))
                    .foregroundStyle(Palette.ink)
                    .contentTransition(.numericText())
            }
            Text(tr("Preparing \(name)'s guide", "نجهّز دليل \(name)"))
                .font(.serifSize(28))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    HStack(spacing: 12) {
                        Image(systemName: index < shown ? "checkmark.circle.fill" : "circle.dotted")
                            .foregroundStyle(index < shown ? Palette.sage : Palette.inkFaint)
                            .contentTransition(.symbolEffect(.replace))
                        Text(line)
                            .font(.subheadline)
                            .foregroundStyle(index < shown ? Palette.ink : Palette.inkFaint)
                    }
                }
            }
            .card()
            Spacer()
        }
        .padding(Metrics.pad)
        .readableWidth()
        .task {
            for i in 1...lines.count {
                try? await Task.sleep(for: .milliseconds(650))
                withAnimation(.smooth) {
                    shown = i
                    progress = Double(i) / Double(lines.count)
                }
            }
            try? await Task.sleep(for: .milliseconds(700))
            onDone()
        }
        .sensoryFeedback(.success, trigger: shown == lines.count)
    }
}

// MARK: - Welcome mark

/// Concentric rings that breathe like a slow heartbeat around a small heart.
struct HeartbeatMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var beat = false

    var body: some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle()
                    .stroke(Palette.clay.opacity(0.18 - Double(i) * 0.04), lineWidth: 1.5)
                    .scaleEffect(beat ? 1.0 + CGFloat(i) * 0.22 : 0.85 + CGFloat(i) * 0.2)
            }
            Circle()
                .fill(Palette.surface)
                .frame(width: 110, height: 110)
                .shadow(color: Palette.clay.opacity(0.18), radius: 24, y: 10)
            Image(systemName: "heart.fill")
                .font(.system(size: 40))
                .foregroundStyle(Palette.clay)
                .scaleEffect(beat ? 1.06 : 0.94)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { beat = true }
        }
        .accessibilityHidden(true)
    }
}
