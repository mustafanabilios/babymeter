import CoreData
import Observation
import SwiftUI
import UserNotifications

// What the rest of the family added, gathered in one place.
//
// The list is read from the family's own records (each one says who saved it), not from a log of
// notifications. So nothing is missed when a phone was off or notifications were not allowed, and every
// line is always written in the language the app is in right now.

struct FamilyUpdate: Identifiable, Equatable {
    enum Kind: String, Codable {
        case moment, first, tooth, growth, milestone, temperature, medicine, symptom, question, basics, media, food

        var symbol: String {
            switch self {
            case .moment: "photo.fill"
            case .media: "photo.stack.fill"
            case .first: "sparkles"
            case .tooth: "mouth.fill"
            case .growth: "ruler.fill"
            case .milestone: "checkmark.seal.fill"
            case .temperature: "thermometer.medium"
            case .medicine: "pills.fill"
            case .symptom: "list.bullet.clipboard.fill"
            case .question: "questionmark.bubble.fill"
            case .basics: "drop.fill"
            case .food: "fork.knife"
            }
        }

        var tint: Color {
            switch self {
            case .moment, .media, .first, .food: Palette.clay
            case .tooth, .question: Palette.lilac
            case .growth, .milestone: Palette.sage
            case .temperature: Palette.alert
            case .medicine, .basics: Palette.sky
            case .symptom: Palette.butter
            }
        }

        var soft: Color {
            switch self {
            case .moment, .media, .first, .food: Palette.claySoft
            case .tooth, .question: Palette.lilacSoft
            case .growth, .milestone: Palette.sageSoft
            case .temperature: Palette.alertSoft
            case .medicine, .basics: Palette.skySoft
            case .symptom: Palette.butterSoft
            }
        }
    }

    /// Where tapping it leads.
    enum Destination: Equatable { case open(SearchTarget), visit, growth, today, foods }

    let id: String
    let kind: Kind
    let author: String?
    let date: Date
    let title: String
    let detail: String
    let photo: Data?
    let photoKey: String
    let destination: Destination
    /// The baby it is about: a phone can follow more than one.
    var baby = ""
    var babyName = ""
    /// The iPhone notification that stands for it. A person's day of feeds and diapers keeps one, updated quietly.
    var noticeID: String { kind == .basics ? "family-" + id.components(separatedBy: "#")[0] : "family-" + id }

    static func == (a: FamilyUpdate, b: FamilyUpdate) -> Bool {
        a.id == b.id && a.title == b.title && a.detail == b.detail && a.photo?.count == b.photo?.count
    }
}

/// One list, one count. The bell, the number on the app's icon and the notifications on the iPhone all come
/// from here, so they always agree: something stays new until the parent opens it or marks everything as seen.
@MainActor
@Observable
final class FamilyInbox {
    static let shared = FamilyInbox()

    private(set) var updates: [FamilyUpdate] = []
    private(set) var unreadIDs: Set<String> = []
    var unread: Int { unreadIDs.count }
    /// More than one baby on this phone: each line says which one it is about.
    private(set) var severalBabies = false

    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var badge = -1

    private static let days: Double = 45
    private static let limit = 120
    private static let seenKey = "inbox.seen"
    private static let noticedKey = "inbox.noticed"

    /// Runs from launch, also when iCloud wakes the app in the background and no screen is built.
    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: .babyMeterDataChanged, object: nil, queue: nil) { _ in
            Task { @MainActor in FamilyInbox.shared.scheduleRefresh() }
        }
        scheduleRefresh()
    }

    func scheduleRefresh() {
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))   // an import arrives as a burst of small changes
            guard !Task.isCancelled else { return }
            refresh()
        }
    }

    func refresh() {
        let request = NSFetchRequest<Baby>(entityName: "Baby")
        let babies = ((try? Persistence.shared.viewContext.fetch(request)) ?? []).filter { !$0.isDeleted }
        severalBabies = babies.count > 1

        let defaults = UserDefaults.standard
        let seenBefore = Set(defaults.stringArray(forKey: Self.seenKey) ?? [])
        let noticedBefore = Set(defaults.stringArray(forKey: Self.noticedKey) ?? [])
        var seen = seenBefore, noticed = noticedBefore
        var list: [FamilyUpdate] = []
        var fresh: [FamilyUpdate] = []
        for baby in babies {
            let uri = baby.objectID.uriRepresentation().absoluteString
            let own = Self.collect(for: baby).map { u in
                var v = u
                v.baby = uri
                v.babyName = baby.displayName
                return v
            }
            // When a baby first appears on this phone (an update of the app, or joining a family), its past isn't news.
            let key = "inbox.since." + (baby.uuid?.uuidString ?? uri)
            let since: Date
            if let known = defaults.object(forKey: key) as? Date { since = known } else {
                since = .now
                defaults.set(since, forKey: key)
            }
            for u in own {
                if u.date < since.addingTimeInterval(-2 * 86_400) { seen.insert(u.id) }
                if u.date < since { noticed.insert(u.id) } else if !seen.contains(u.id), !noticed.contains(u.id) { fresh.append(u) }
            }
            list += own
        }
        list.sort { $0.date > $1.date }
        if list != updates { updates = list }

        let ids = Set(list.map(\.id))
        noticed.formUnion(fresh.map(\.id))
        let gone = updatesGone(from: noticed.subtracting(ids))
        Self.remember(seen.subtracting(seenBefore), Self.seenKey)
        Self.remember(noticed.subtracting(noticedBefore), Self.noticedKey)
        let new = ids.subtracting(seen)
        if new != unreadIDs { unreadIDs = new }
        if !gone.isEmpty, !babies.isEmpty { FamilyNotices.withdraw(gone) }

        FamilyNotices.post(fresh.sorted { $0.date < $1.date }, unread: unread)
        showBadge()
    }

    /// Notifications for things that were deleted since. A day's running total replaces its own notification instead.
    private func updatesGone(from ids: Set<String>) -> [String] {
        ids.filter { !$0.hasPrefix("basics-") }.map { "family-" + $0 }
    }

    func isUnread(_ update: FamilyUpdate) -> Bool { unreadIDs.contains(update.id) }

    func update(id: String) -> FamilyUpdate? { updates.first { $0.id == id } }

    func markSeen(_ update: FamilyUpdate) { markSeen([update]) }

    func markAllSeen() { markSeen(updates) }

    private func markSeen(_ list: [FamilyUpdate]) {
        let known = Set(UserDefaults.standard.stringArray(forKey: Self.seenKey) ?? [])
        Self.remember(Set(list.map(\.id)).subtracting(known), Self.seenKey)
        unreadIDs.subtract(list.map(\.id))
        FamilyNotices.withdraw(list.map(\.noticeID))
        // The "6 new things" notification has no line of its own: it goes with the last unread one.
        if unreadIDs.isEmpty { FamilyNotices.withdraw([FamilyNotices.summaryID]) }
        showBadge()
    }

    /// Added at the end, oldest forgotten first: far more than the list ever holds.
    private static func remember(_ ids: Set<String>, _ key: String) {
        guard !ids.isEmpty else { return }
        let all = (UserDefaults.standard.stringArray(forKey: key) ?? []) + ids
        UserDefaults.standard.set(Array(all.suffix(2_000)), forKey: key)
    }

    private func showBadge() {
        guard badge != unread, !ScreenshotMode.isActive || ScreenshotMode.checksNotices else { return }
        badge = unread
        UNUserNotificationCenter.current().setBadgeCount(unread)
    }

    // MARK: Gathering

    private static func collect(for baby: Baby) -> [FamilyUpdate] {
        let mine = FamilyActivity.myNames.union(AppState.shared.role.titles)
        let since = Date.now.addingTimeInterval(-days * 86_400)
        let birth = baby.birth
        var out: [FamilyUpdate] = []

        // Two parents can go by the same default name ("Mom" on both phones). What this phone received from
        // iCloud under that name was saved somewhere else, so it counts as the family's.
        let titles = Set(ParentRole.allCases.flatMap(\.titles))
        let arrivals = FamilyArrivals.all
        let foreign = FamilyArrivals.foreign

        /// The name of the family member who saved it, or nil when it was this parent (or unknown).
        func other(_ name: String?, _ object: NSManagedObject? = nil) -> String? {
            let n = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if n.isEmpty { return nil }
            if !mine.contains(n) { return n }
            if let object, foreign.contains(object.cacheKey) { return n }
            guard titles.contains(n), let object, arrivals[object.cacheKey] != nil else { return nil }
            return n
        }
        func at(_ date: Date?) -> String { date.map { tr("At \(BabyAge.text(birthDate: birth, at: $0))", "بعمر \(BabyAge.text(birthDate: birth, at: $0))") } ?? "" }

        for m in baby.momentList {
            guard let who = other(m.createdBy, m), let when = m.createdAt ?? m.date, when >= since else { continue }
            let note = (m.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let count = m.mediaCount
            let title = m.hasVideo ? tr("New moment with a video", "لحظة جديدة مع فيديو")
                : count > 1 ? tr("New moment with \(count) photos", "لحظة جديدة فيها \(Count.make(count, "", "", "صورة", "صورتان", "صور", "صورة"))")
                : count == 1 ? tr("New photo", "صورة جديدة") : tr("New moment", "لحظة جديدة")
            out.append(FamilyUpdate(id: "moment-" + (m.uuid?.uuidString ?? m.cacheKey), kind: .moment, author: who, date: when,
                                    title: title, detail: note.isEmpty ? at(m.date) : note, photo: m.photo, photoKey: m.cacheKey,
                                    destination: .open(.moment(m.objectID))))
        }
        for item in FirstsReelData.items(for: baby) {
            guard let f = item.first, let who = other(f.createdBy, f), let when = f.createdAt ?? f.date, when >= since else { continue }
            out.append(FamilyUpdate(id: "first-" + (f.uuid?.uuidString ?? f.cacheKey), kind: .first, author: who, date: when,
                                    title: tr("A new first: \(f.title)", "أول مرة جديدة: \(f.title)"), detail: at(f.date),
                                    photo: f.photo, photoKey: f.cacheKey, destination: .open(.first(item.id))))
        }
        for t in baby.toothList {
            guard let who = other(t.createdBy, t), let when = t.createdAt ?? t.date, when >= since else { continue }
            out.append(FamilyUpdate(id: "tooth-" + (t.uuid?.uuidString ?? t.cacheKey), kind: .tooth, author: who, date: when,
                                    title: tr("A new tooth", "سنّ جديد"), detail: at(t.date), photo: nil, photoKey: "", destination: .growth))
        }
        for g in baby.growthList {
            // A measurement is dated the day it was taken, which can be weeks ago: what counts here is when it arrived.
            guard let who = other(g.createdBy, g), let when = arrivals[g.cacheKey] ?? g.date, when >= since else { continue }
            let units = AppState.shared.units
            let parts = [g.weightKg > 0 ? units.weight(g.weightKg) : "", g.lengthCm > 0 ? units.length(g.lengthCm) : ""].filter { !$0.isEmpty }
            out.append(FamilyUpdate(id: "growth-" + (g.uuid?.uuidString ?? g.cacheKey), kind: .growth, author: who, date: when,
                                    title: tr("New measurement", "قياس جديد"), detail: parts.joined(separator: " · "),
                                    photo: nil, photoKey: "", destination: .growth))
        }
        for c in baby.checkList where c.status == MilestoneAnswer.yes.rawValue {
            guard let who = other(c.updatedBy), let when = c.date, when >= since,
                  let id = c.milestoneID, let milestone = Milestones.milestone(id: id) else { continue }
            out.append(FamilyUpdate(id: "skill-\(id)-\(Int(when.timeIntervalSince1970))", kind: .milestone, author: who, date: when,
                                    title: tr("New skill", "مهارة جديدة"), detail: milestone.text.text, photo: nil, photoKey: "", destination: .growth))
        }
        for log in baby.healthList {
            guard let who = other(log.createdBy, log), let when = log.start, when >= since, let kind = log.healthKind else { continue }
            let title: String, shown: FamilyUpdate.Kind
            switch kind {
            case .temperature: title = tr("Temperature \(TempUnit.text(log.amount))", "الحرارة \(TempUnit.text(log.amount))"); shown = .temperature
            case .medicine: title = tr("Gave medicine", "أُعطي دواء"); shown = .medicine
            case .symptom: title = tr("Symptoms", "أعراض"); shown = .symptom
            case .question: title = tr("A question for the doctor", "سؤال للطبيب"); shown = .question
            }
            out.append(FamilyUpdate(id: "health-" + (log.uuid?.uuidString ?? log.cacheKey), kind: shown, author: who, date: when,
                                    title: title, detail: kind == .temperature ? "" : log.healthTitle, photo: nil, photoKey: "", destination: .visit))
        }
        // A food's first time, and anything that showed up after one. Repeats aren't news.
        let diary = baby.foodDiary
        for log in baby.foodList {
            guard let who = other(log.createdBy, log), let when = arrivals[log.cacheKey] ?? log.start, when >= since else { continue }
            let id = "food-" + (log.uuid?.uuidString ?? log.cacheKey), name = FoodCatalog.name(log.foodID)
            if diary.tried[log.foodID]?.firstLog == log.objectID {
                out.append(FamilyUpdate(id: id, kind: .food, author: who, date: when, title: tr("New food: \(name)", "طعام جديد: \(name)"),
                                        detail: log.liking.map { "\($0.emoji) \($0.title.text)" } ?? "", photo: nil, photoKey: "", destination: .foods))
            }
            if !log.foodReactions.isEmpty {
                out.append(FamilyUpdate(id: id + "-reaction", kind: .food, author: who, date: when, title: tr("A reaction after \(name)", "تفاعل بعد \(name)"),
                                        detail: log.foodReactions.map(\.title.text).joined(separator: L10n.isArabic ? "، " : ", "),
                                        photo: nil, photoKey: "", destination: .foods))
            }
        }
        // Feeds, diapers and naps would bury everything else, so each person's day becomes one line.
        let calendar = Calendar.current
        var days: [String: [CareLog]] = [:]
        for log in baby.logList {
            guard let who = other(log.createdBy), let when = log.start, when >= since else { continue }
            days["\(Int(calendar.startOfDay(for: when).timeIntervalSince1970))|\(who)", default: []].append(log)
        }
        for (key, logs) in days {
            guard let latest = logs.compactMap(\.start).max(), let who = key.split(separator: "|", maxSplits: 1).last.map(String.init) else { continue }
            func n(_ k: CareKind) -> Int { logs.filter { $0.kind == k.rawValue }.count }
            let diapers = n(.wet) + n(.dirty)
            let parts = [n(.feed) > 0 ? Count.make(n(.feed), "feed", "feeds", "رضعة واحدة", "رضعتان", "رضعات", "رضعة") : "",
                         diapers > 0 ? Count.make(diapers, "diaper", "diapers", "حفاض واحد", "حفاضان", "حفاضات", "حفاضًا") : "",
                         n(.sleep) > 0 ? Count.make(n(.sleep), "nap", "naps", "نومة واحدة", "نومتان", "نومات", "نومة") : ""].filter { !$0.isEmpty }
            out.append(FamilyUpdate(id: "basics-\(baby.uuid?.uuidString ?? baby.cacheKey)-\(key)#\(logs.count)", kind: .basics, author: who, date: latest,
                                    title: tr("The day's basics", "أساسيات اليوم"), detail: parts.joined(separator: " · "),
                                    photo: nil, photoKey: "", destination: .today))
        }
        // Photos added later to a moment that was already there: the record doesn't say who, the import does.
        for event in FamilyMediaLog.all where event.date >= since {
            guard let m = baby.momentList.first(where: { $0.uuid?.uuidString == event.moment }) else { continue }
            out.append(FamilyUpdate(id: "media-\(event.moment)-\(Int(event.date.timeIntervalSince1970))", kind: .media, author: nil, date: event.date,
                                    title: tr("More photos in a moment", "صور جديدة في لحظة"),
                                    detail: (m.note ?? "").isEmpty ? at(m.date) : (m.note ?? ""), photo: m.photo, photoKey: m.cacheKey,
                                    destination: .open(.moment(m.objectID))))
        }
        return Array(out.sorted { $0.date > $1.date }.prefix(limit))
    }
}

/// Media another family member added to an existing moment, noted when it arrives from iCloud.
enum FamilyMediaLog {
    struct Event: Codable { let moment: String; let date: Date }
    private static let key = "inbox.media"

    static var all: [Event] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Event].self, from: data)) ?? []
    }

    static func add(moment: String) {
        var list = all
        // Ten photos added together are one update.
        if let last = list.last, last.moment == moment, Date.now.timeIntervalSince(last.date) < 600 { return }
        list.append(Event(moment: moment, date: .now))
        if let data = try? JSONEncoder().encode(Array(list.suffix(60))) { UserDefaults.standard.set(data, forKey: key) }
    }
}

/// When this phone received a record from iCloud, for what the record can't say itself: when a measurement was
/// really added, and whether something saved under this parent's own name came from another phone.
enum FamilyArrivals {
    private static let key = "inbox.arrivals"

    static var all: [String: Date] { UserDefaults.standard.dictionary(forKey: key) as? [String: Date] ?? [:] }

    /// Saved with another person's iCloud account, whatever name it carries.
    static var foreign: Set<String> { Set(UserDefaults.standard.stringArray(forKey: "inbox.foreign") ?? []) }

    static func addForeign(_ objects: [NSManagedObject]) {
        guard !objects.isEmpty else { return }
        let list = (UserDefaults.standard.stringArray(forKey: "inbox.foreign") ?? []) + objects.map(\.cacheKey)
        UserDefaults.standard.set(Array(list.suffix(400)), forKey: "inbox.foreign")
    }

    static func add(_ objects: [NSManagedObject]) {
        guard !objects.isEmpty else { return }
        var map = all
        for object in objects { map[object.cacheKey] = .now }
        if map.count > 400 { for old in map.sorted(by: { $0.value < $1.value }).prefix(map.count - 400) { map[old.key] = nil } }
        UserDefaults.standard.set(map, forKey: key)
    }
}

/// What a parent is called on screen. "Mom" saved on a phone in English is «ماما» here.
enum FamilyNames {
    static func shown(_ name: String) -> String {
        if ParentRole.mom.titles.contains(name) { return tr("Mom", "ماما") }
        if ParentRole.dad.titles.contains(name) { return tr("Dad", "بابا") }
        return name
    }
}

// MARK: - On the iPhone

/// The same updates as notifications: who, what, for which baby, with the photo.
@MainActor
enum FamilyNotices {
    static let summaryID = "family-summary"

    static func withdraw(_ ids: [String]) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }

    static func post(_ list: [FamilyUpdate], unread: Int) {
        guard !list.isEmpty, !ScreenshotMode.isActive || ScreenshotMode.checksNotices else { return }
        let app = UIApplication.shared
        var hold = UIBackgroundTaskIdentifier.invalid
        hold = app.beginBackgroundTask { app.endBackgroundTask(hold); hold = .invalid }
        Task { @MainActor in
            let loud = list.filter { $0.kind != .basics }
            if loud.count > 5 {
                // Back online after days away: one line, not a wall of them.
                await add(summary(loud, unread: unread), id: summaryID)
            } else {
                for u in loud { await add(await content(u, unread: unread), id: u.noticeID) }
            }
            for u in list where u.kind == .basics { await add(await content(u, unread: unread), id: u.noticeID) }
            if hold != .invalid { app.endBackgroundTask(hold); hold = .invalid }
        }
    }

    private static func add(_ content: UNNotificationContent, id: String) async {
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    private static func content(_ u: FamilyUpdate, unread: Int) async -> UNNotificationContent {
        let c = UNMutableNotificationContent()
        let who = u.author.map(FamilyNames.shown)
        c.title = who.map { tr("New from \($0)", "جديد من \($0)") } ?? tr("New in \(u.babyName)'s family", "جديد في عائلة \(u.babyName)")
        c.subtitle = u.babyName
        c.body = line(u)
        c.badge = NSNumber(value: unread)
        c.threadIdentifier = "family-" + u.baby
        c.userInfo = ["family": u.id, "babyURI": u.baby]
        if u.kind == .basics {
            // Waits in Notification Center without a sound or lighting the screen: feeds are logged day and night.
            c.interruptionLevel = .passive
        } else {
            c.sound = .default
        }
        if let photo = u.photo {
            let file = await Task.detached(priority: .userInitiated) { () -> URL? in
                guard let cg = ImageTools.downscaled(photo, maxSide: 900), let jpeg = UIImage(cgImage: cg).jpegData(compressionQuality: 0.8) else { return nil }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("notice-\(UUID().uuidString).jpg")
                return (try? jpeg.write(to: url)) != nil ? url : nil
            }.value
            if let file, let picture = try? UNNotificationAttachment(identifier: "photo", url: file) { c.attachments = [picture] }
        }
        return c
    }

    private static func line(_ u: FamilyUpdate) -> String {
        let look = tr("Go and have a look!", "هيا شاهدها!")
        func with(_ text: String) -> String { u.detail.isEmpty ? text : "\(text): \(u.detail)" }
        switch u.kind {
        case .first: return (u.photo == nil ? u.title : tr("\(u.title), with a photo", "\(u.title)، مع صورة")) + ". " + look
        case .moment: return with(u.title) + "\n" + look
        case .media: return u.title + ". " + look
        case .tooth: return u.title + " 🦷"
        case .temperature: return u.title
        case .growth, .milestone, .medicine, .symptom, .question, .basics, .food: return with(u.title)
        }
    }

    private static func summary(_ list: [FamilyUpdate], unread: Int) -> UNNotificationContent {
        let c = UNMutableNotificationContent()
        let names = Array(Set(list.compactMap(\.author).map(FamilyNames.shown))).sorted()
        let babies = Array(Set(list.map(\.babyName))).sorted()
        c.title = babies.count == 1 ? tr("New in \(babies[0])'s family", "جديد في عائلة \(babies[0])") : tr("New in your family", "جديد في عائلتك")
        let count = Count.make(list.count, "new thing", "new things", "إضافة جديدة", "إضافتان جديدتان", "إضافات جديدة", "إضافة جديدة")
        c.body = names.isEmpty ? count : tr("\(count) from \(names.joined(separator: ", "))", "\(count) من \(names.joined(separator: " و"))")
        c.sound = .default
        c.badge = NSNumber(value: unread)
        c.userInfo = ["family": "all"]
        return c
    }
}
