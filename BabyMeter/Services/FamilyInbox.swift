import CloudKit
import CoreData
import Observation
import SwiftUI

// What the rest of the family added, gathered in one place.
//
// The list is read from the family's own records (each one says who saved it), not from a log of
// notifications. So nothing is missed when a phone was off or notifications were not allowed, and every
// line is always written in the language the app is in right now.

struct FamilyUpdate: Identifiable, Equatable {
    enum Kind: String, Codable {
        case moment, first, tooth, growth, milestone, temperature, medicine, symptom, question, basics, media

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
            }
        }

        var tint: Color {
            switch self {
            case .moment, .media, .first: Palette.clay
            case .tooth, .question: Palette.lilac
            case .growth, .milestone: Palette.sage
            case .temperature: Palette.alert
            case .medicine, .basics: Palette.sky
            case .symptom: Palette.butter
            }
        }

        var soft: Color {
            switch self {
            case .moment, .media, .first: Palette.claySoft
            case .tooth, .question: Palette.lilacSoft
            case .growth, .milestone: Palette.sageSoft
            case .temperature: Palette.alertSoft
            case .medicine, .basics: Palette.skySoft
            case .symptom: Palette.butterSoft
            }
        }
    }

    /// Where tapping it leads.
    enum Destination: Equatable { case open(SearchTarget), visit, growth, today }

    let id: String
    let kind: Kind
    let author: String?
    let date: Date
    let title: String
    let detail: String
    let photo: Data?
    let photoKey: String
    let destination: Destination

    static func == (a: FamilyUpdate, b: FamilyUpdate) -> Bool {
        a.id == b.id && a.title == b.title && a.detail == b.detail && a.photo?.count == b.photo?.count
    }
}

@MainActor
@Observable
final class FamilyInbox {
    static let shared = FamilyInbox()

    private(set) var updates: [FamilyUpdate] = []
    private(set) var unread = 0

    @ObservationIgnored private weak var baby: Baby?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pending: Task<Void, Never>?

    private static let days: Double = 45
    private static let limit = 120

    /// Follows this baby from now on. The list refreshes itself whenever the family's data changes.
    func follow(_ baby: Baby) {
        self.baby = baby
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: .babyMeterDataChanged, object: nil, queue: .main) { _ in
                Task { @MainActor in FamilyInbox.shared.scheduleRefresh() }
            }
        }
        refresh()
    }

    private func scheduleRefresh() {
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))   // an import arrives as a burst of small changes
            guard !Task.isCancelled else { return }
            refresh()
        }
    }

    func refresh() {
        guard let baby, !baby.isDeleted, baby.managedObjectContext != nil else { updates = []; unread = 0; return }
        let list = Self.collect(for: baby)
        if list != updates { updates = list }
        let key = Self.seenKey(baby)
        let seen: Set<String>
        if let stored = UserDefaults.standard.stringArray(forKey: key) {
            seen = Set(stored)
        } else {
            // First time: what is older than two days is not news.
            let cutoff = Date.now.addingTimeInterval(-2 * 86_400)
            seen = Set(list.filter { $0.date < cutoff }.map(\.id))
            UserDefaults.standard.set(Array(seen), forKey: key)
        }
        let count = list.filter { !seen.contains($0.id) }.count
        if count != unread { unread = count }
    }

    func isUnread(_ update: FamilyUpdate) -> Bool {
        guard let baby else { return false }
        return !Set(UserDefaults.standard.stringArray(forKey: Self.seenKey(baby)) ?? []).contains(update.id)
    }

    var unreadIDs: Set<String> {
        guard let baby else { return [] }
        let seen = Set(UserDefaults.standard.stringArray(forKey: Self.seenKey(baby)) ?? [])
        return Set(updates.map(\.id)).subtracting(seen)
    }

    func markAllSeen() {
        guard let baby else { return }
        UserDefaults.standard.set(updates.map(\.id), forKey: Self.seenKey(baby))
        unread = 0
    }

    private static func seenKey(_ baby: Baby) -> String { "inbox.seen." + (baby.uuid?.uuidString ?? baby.cacheKey) }

    // MARK: Gathering

    private static func collect(for baby: Baby) -> [FamilyUpdate] {
        let mine = FamilyActivity.myNames.union(AppState.shared.role.titles)
        let since = Date.now.addingTimeInterval(-days * 86_400)
        let birth = baby.birth
        var out: [FamilyUpdate] = []

        /// The name of the family member who saved it, or nil when it was this parent (or unknown).
        func clean(_ name: String?) -> String { (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        // Two parents can go by the same name ("Mom" on both phones). iCloud knows whose account saved it.
        let doubtful: [NSManagedObject] = baby.momentList.filter { mine.contains(clean($0.createdBy)) && ($0.createdAt ?? $0.date ?? .distantPast) >= since }
            + baby.firstList.filter { mine.contains(clean($0.createdBy)) && ($0.createdAt ?? $0.date ?? .distantPast) >= since }
            + baby.healthList.filter { mine.contains(clean($0.createdBy)) && ($0.start ?? .distantPast) >= since }
        let foreign = FamilyOrigin.savedByOthers(doubtful, baby: baby)
        func other(_ name: String?, _ object: NSManagedObject? = nil) -> String? {
            let n = clean(name)
            if n.isEmpty { return nil }
            if mine.contains(n) { return object.map { foreign.contains($0.objectID) } == true ? n : nil }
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
            guard let who = other(t.createdBy), let when = t.createdAt ?? t.date, when >= since else { continue }
            out.append(FamilyUpdate(id: "tooth-" + (t.uuid?.uuidString ?? t.cacheKey), kind: .tooth, author: who, date: when,
                                    title: tr("A new tooth", "سنّ جديد"), detail: at(t.date), photo: nil, photoKey: "", destination: .growth))
        }
        for g in baby.growthList {
            guard let who = other(g.createdBy), let when = g.date, when >= since else { continue }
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
            out.append(FamilyUpdate(id: "basics-\(key)-\(logs.count)", kind: .basics, author: who, date: latest,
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

/// Which records another iCloud account created, asked once per record.
@MainActor
enum FamilyOrigin {
    private static var known: [NSManagedObjectID: Bool] = [:]

    static func savedByOthers(_ objects: [NSManagedObject], baby: Baby) -> Set<NSManagedObjectID> {
        let persistence = Persistence.shared
        let isShared = baby.objectID.persistentStore == persistence.sharedStore
            || ((try? persistence.container.fetchShares(matching: [baby.objectID])) ?? [:]).isEmpty == false
        guard isShared else { return [] }
        let new = objects.map(\.objectID).filter { !$0.isTemporaryID && known[$0] == nil }
        if !new.isEmpty {
            for (id, record) in persistence.container.records(for: new) {
                guard let creator = record.creatorUserRecordID else { continue }
                known[id] = creator.recordName != CKCurrentUserDefaultName
            }
        }
        return Set(objects.map(\.objectID).filter { known[$0] == true })
    }
}
