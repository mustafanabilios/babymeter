import Foundation
import CoreData

/// Launch arguments used only by the screenshot workflow (Simulator), never by people:
///   -BMOnboardingStep 3   opens onboarding at that step with sample answers
///   -BMPaywall A|B        opens that paywall with sample prices
///   env BM_PHOTOS=/a.jpg,/b.jpg  sample photos for the personal paywall
enum ScreenshotMode {
    private static let args = ProcessInfo.processInfo.arguments

    private static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: "-\(key)"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static let onboardingStep: Int? = value("BMOnboardingStep").flatMap(Int.init)
    static let paywall: PaywallVariant? = value("BMPaywall").flatMap(PaywallVariant.init(rawValue:))
    static let scrollToEnd = args.contains("-BMScrollEnd")
    /// -BMDemo today|grow|guide|memories opens that tab with a sample baby (Simulator only).
    static let demoTab: MainTab? = value("BMDemo").flatMap(MainTab.init(rawValue:))
    /// -BMDemoScreen story|poster|play|family|teething|growth opens that screen over the demo tab.
    static let demoScreen: String? = value("BMDemoScreen")
    /// -BMFilm cinema|story|night|joy picks the template for the studio and film checks.
    static let filmStyle: String? = value("BMFilm")
    /// -BMDemoScreen notices posts real notifications for the sample family and writes down what iOS shows.
    static let checksNotices = value("BMDemoScreen") == "notices"
    /// -BMDemoScreen shareout|shareform and -BMIntake: the share sheet and what it leaves work as on a phone.
    static let checksSharing = ["shareout", "shareform"].contains(value("BMDemoScreen") ?? "") || args.contains("-BMIntake")
    static let searchQuery: String = value("BMSearch") ?? ""
    /// -BMSplashDemo plays the launch splash in the Simulator (for recording it).
    static let splashDemo = args.contains("-BMSplashDemo")
    static var isActive: Bool { onboardingStep != nil || paywall != nil || demoTab != nil || splashDemo }

    /// -BMReal seed|run launches exactly as on a parent's phone (splash, saved store, iCloud set up, widgets), not as
    /// a demo. `seed` first saves the sample family; `run` then opens it from disk. The release check uses it.
    static let realRun: String? = value("BMReal")

    static let photos: [Data] = (ProcessInfo.processInfo.environment["BM_PHOTOS"] ?? "")
        .split(separator: ",")
        .compactMap { try? Data(contentsOf: URL(fileURLWithPath: String($0))) }

    static var sampleName: String { tr("Osama", "أسامة") }

    /// Sample prices so the paywalls render in the Simulator, where no store products load.
    static func price(_ plan: PlanKind) -> String? {
        guard isActive else { return nil }
        switch plan {
        case .annual: return "$19.99"
        case .monthly: return "$2.99"
        case .lifetime: return "$49.99"
        }
    }

    /// Fills the local Simulator store with a sample baby: Osama, 11 months, a few firsts,
    /// moments, teeth, milestones and growth entries. Runs once per install.
    @MainActor
    static func seedDemo(into persistence: Persistence) {
        guard demoTab != nil || realRun == "seed" else { return }
        let context = persistence.viewContext
        let request = NSFetchRequest<Baby>(entityName: "Baby")
        if let count = try? context.count(for: request), count > 0 { return }
        let cal = Calendar.current
        let birth = cal.date(byAdding: .day, value: -350, to: .now) ?? .now
        func day(_ d: Int) -> Date { cal.date(byAdding: .day, value: d, to: birth) ?? birth }
        let baby = persistence.newBaby()
        baby.name = sampleName
        baby.sex = "boy"
        baby.birthDate = birth
        baby.photo = photos.count > 2 ? photos[2] : photos.last
        func pic(_ i: Int) -> Data? { photos.indices.contains(i) ? photos[i] : nil }
        // photos: 0 walk, 1 fifth tooth, 2 face, 3 bath, 4 outing, 5 with dad
        let firsts: [(String, Int, Data?)] = [("bath", 12, pic(3)), ("outing", 20, pic(4)), ("smile", 45, pic(2)), ("coo", 70, nil),
                                             ("laugh", 110, pic(5)), ("roll", 130, nil), ("sit", 190, nil), ("food", 185, nil),
                                             ("tooth", 220, pic(1)), ("crawl", 250, nil), ("wave", 300, nil), ("stand", 320, nil),
                                             ("steps", 340, pic(0))]
        for (kind, d, photo) in firsts {
            let f = persistence.make(FirstMoment.self, for: baby)
            f.baby = baby; f.uuid = UUID(); f.kind = kind; f.date = day(d); f.photo = photo; f.createdAt = day(d); f.createdBy = "Mom"
        }
        for (i, idx) in [4, 3, 5, 1, 0].enumerated() {
            guard let photo = pic(idx) else { continue }
            let m = persistence.make(Moment.self, for: baby)
            m.baby = baby; m.uuid = UUID(); m.date = day(60 + i * 70); m.photo = photo; m.createdAt = m.date; m.createdBy = i.isMultiple(of: 2) ? "Mom" : "Dad"
            if i == 4 {
                m.createdAt = Date.now.addingTimeInterval(-2_400)
                m.createdBy = tr("Dad", "بابا")
                m.note = tr("Look who's walking!", "انظروا من يمشي!")
            }
        }
        for (i, id) in ["O", "P", "E", "F", "D"].enumerated() {
            let t = persistence.make(ToothRecord.self, for: baby)
            t.baby = baby; t.uuid = UUID(); t.toothID = id; t.date = day(200 + i * 30); t.createdAt = t.date
        }
        for milestone in Milestones.all where milestone.months <= 9 {
            let c = persistence.make(MilestoneCheck.self, for: baby)
            c.baby = baby; c.uuid = UUID(); c.milestoneID = milestone.id; c.status = MilestoneAnswer.yes.rawValue; c.date = day(milestone.months * 30)
        }
        for (i, (w, l)) in [(3.4, 50.0), (5.6, 58.0), (7.4, 65.0), (8.6, 70.5), (9.4, 74.0)].enumerated() {
            let g = persistence.make(GrowthEntry.self, for: baby)
            g.baby = baby; g.uuid = UUID(); g.date = day(i * 80); g.weightKg = w; g.lengthCm = l
        }
        // What the rest of the family added lately, for the inbox.
        func basic(_ kind: CareKind, _ hoursAgo: Double) {
            let l = persistence.make(CareLog.self, for: baby)
            l.baby = baby; l.uuid = UUID(); l.kind = kind.rawValue; l.start = Date.now.addingTimeInterval(-hoursAgo * 3600)
            l.createdBy = tr("Grandma", "تيتا")
        }
        for h in [26.0, 28, 31, 33] { basic(.feed, h) }
        for h in [27.0, 30] { basic(.wet, h) }
        basic(.sleep, 29)
        let weighed = persistence.make(GrowthEntry.self, for: baby)
        weighed.baby = baby; weighed.uuid = UUID(); weighed.date = Date.now.addingTimeInterval(-3 * 86_400)
        weighed.weightKg = 9.7; weighed.lengthCm = 75; weighed.createdBy = tr("Grandma", "تيتا")
        // A sick day and questions for the doctor visit screen.
        let now = Date.now
        func health(_ kind: HealthKind, _ hoursAgo: Double, _ detail: String?, _ temp: Double = 0, _ by: String, end: Date? = nil) {
            let h = persistence.make(CareLog.self, for: baby)
            h.baby = baby; h.uuid = UUID(); h.kind = kind.rawValue; h.start = now.addingTimeInterval(-hoursAgo * 3600)
            h.amount = temp; h.detail = detail; h.createdBy = by; h.end = end
        }
        health(.temperature, 9, nil, 38.4, tr("Dad", "بابا"))
        health(.medicine, 8.5, tr("Paracetamol\n4 ml", "باراسيتامول\n4 مل"), 0, tr("Dad", "بابا"))
        health(.symptom, 8, "runnyNose,cough", 0, tr("Mom", "ماما"))
        health(.temperature, 2.2, nil, 37.9, tr("Mom", "ماما"))
        health(.question, 200, tr("Is it normal that he wakes up twice a night?", "هل طبيعي أن يصحو مرتين في الليل؟"), 0, tr("Mom", "ماما"))
        health(.question, 120, tr("When can he start drinking cow's milk?", "متى يبدأ بشرب حليب البقر؟"), 0, tr("Dad", "بابا"))
        health(.question, 30, tr("His runny nose keeps coming back. Should we worry?", "الرشح يرجع له كل فترة. هل نقلق؟"), 0, tr("Mom", "ماما"))
        // First tastes since 6 months; the newest one is a day old.
        let tastes: [(String, Double, Liking)] = [("oats", 165, .okay), ("sweetpotato", 160, .loved), ("lentils", 155, .loved), ("avocado", 150, .notYet), ("egg", 144, .okay),
            ("egg", 120, .loved), ("egg", 90, .loved), ("banana", 138, .loved), ("yogurt", 132, .loved), ("yogurt", 60, .loved), ("yogurt", 20, .loved), ("chicken", 126, .okay),
            ("bread", 110, .okay), ("bread", 70, .loved), ("bread", 9, .loved), ("zucchini", 100, .notYet), ("peanut", 80, .okay), ("peanut", 50, .loved), ("apple", 40, .loved), ("beef", 24, .loved), ("fish", 1, .loved)]
        for (id, daysAgo, liking) in tastes {
            let l = persistence.make(CareLog.self, for: baby)
            l.baby = baby; l.uuid = UUID(); l.kind = CareLog.foodKind; l.detail = id; l.amount = Double(liking.rawValue)
            l.start = now.addingTimeInterval(-daysAgo * 86_400); l.createdBy = daysAgo == 1 ? tr("Dad", "بابا") : "Mom"
        }
        persistence.save()
    }
}
