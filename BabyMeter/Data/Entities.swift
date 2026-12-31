import CoreData
import UIKit

// Hand-written Core Data classes (codegen off) so every type is exactly what the UI needs.
// All attributes are optional or defaulted and every relationship has an inverse:
// that is what CloudKit mirroring and sharing require.

@objc(Baby)
public class Baby: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var name: String?
    @NSManaged public var birthDate: Date?
    @NSManaged public var sex: String?
    @NSManaged public var gestationalWeeks: Int16
    @NSManaged public var photo: Data?
    @NSManaged public var createdAt: Date?
    @NSManaged public var checks: NSSet?
    @NSManaged public var firsts: NSSet?
    @NSManaged public var moments: NSSet?
    @NSManaged public var growth: NSSet?
    @NSManaged public var logs: NSSet?
    @NSManaged public var teeth: NSSet?
}

/// Sorted lists and lookups, worked out once per change of the family's data instead of on every redraw.
/// Main thread only, and kept beside the records rather than inside them: Core Data creates and recycles
/// its objects itself, so a class it manages holds nothing but what is stored.
private enum BabyMemo {
    private static var values: [NSManagedObjectID: [String: (count: Int, value: Any)]] = [:]
    private static var tick = -1

    static func get(_ id: NSManagedObjectID, _ key: String, _ count: Int) -> Any? {
        if tick != DataClock.tick {
            values.removeAll(keepingCapacity: true)
            tick = DataClock.tick
        }
        guard let hit = values[id]?[key], hit.count == count else { return nil }
        return hit.value
    }

    static func set(_ id: NSManagedObjectID, _ key: String, _ count: Int, _ value: Any) {
        values[id, default: [:]][key] = (count, value)
    }
}

/// Counts changes to the family's data on the main context. Anything derived from it stays valid until the count moves.
enum DataClock {
    private(set) static var tick = 0
    private static var observer: NSObjectProtocol?
    private static var mergeObserver: NSObjectProtocol?

    static func start(_ context: NSManagedObjectContext) {
        guard observer == nil else { return }
        // Something arrived from iCloud. A moment added or deleted on another phone changes the baby's list, not the
        // baby itself, so Core Data doesn't reliably tell the screens that show that list.
        mergeObserver = NotificationCenter.default.addObserver(forName: NSManagedObjectContext.didMergeChangesObjectIDsNotification,
                                                               object: context, queue: nil) { [weak context] _ in
            tick &+= 1
            for case let baby as Baby in context?.registeredObjects ?? [] where !baby.isDeleted { baby.objectWillChange.send() }
        }
        observer = NotificationCenter.default.addObserver(forName: .NSManagedObjectContextObjectsDidChange, object: context, queue: nil) { _ in
            tick &+= 1
            NotificationCenter.default.post(name: .babyMeterDataChanged, object: nil)
        }
    }
}

extension Notification.Name {
    /// Something in the family's data changed: saved here, or arrived from iCloud.
    static let babyMeterDataChanged = Notification.Name("babyMeterDataChanged")
}

@objc(CareLog)
public class CareLog: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var kind: String?
    @NSManaged public var start: Date?
    @NSManaged public var end: Date?
    @NSManaged public var amount: Double
    @NSManaged public var detail: String?
    @NSManaged public var createdBy: String?
    @NSManaged public var baby: Baby?
}

@objc(MilestoneCheck)
public class MilestoneCheck: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var milestoneID: String?
    @NSManaged public var status: Int16
    @NSManaged public var date: Date?
    @NSManaged public var updatedBy: String?
    @NSManaged public var baby: Baby?
}

@objc(FirstMoment)
public class FirstMoment: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var kind: String?
    @NSManaged public var customTitle: String?
    @NSManaged public var date: Date?
    @NSManaged public var note: String?
    @NSManaged public var photo: Data?
    @NSManaged public var createdBy: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var baby: Baby?
}

@objc(Moment)
public class Moment: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var date: Date?
    @NSManaged public var note: String?
    @NSManaged public var photo: Data?
    @NSManaged public var isFavorite: Bool
    @NSManaged public var createdBy: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var baby: Baby?
    @NSManaged public var media: NSSet?
}

/// One photo or video attached to a moment. The moment's own `photo` stays as its cover.
@objc(MomentMedia)
public class MomentMedia: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var kind: String?
    @NSManaged public var data: Data?
    @NSManaged public var poster: Data?
    @NSManaged public var duration: Double
    @NSManaged public var order: Int16
    @NSManaged public var createdAt: Date?
    @NSManaged public var moment: Moment?
}

/// The day one baby tooth came through. `toothID` is the tooth's letter, A–T.
@objc(ToothRecord)
public class ToothRecord: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var toothID: String?
    @NSManaged public var date: Date?
    @NSManaged public var note: String?
    @NSManaged public var createdBy: String?
    @NSManaged public var createdAt: Date?
    @NSManaged public var baby: Baby?
}

@objc(GrowthEntry)
public class GrowthEntry: NSManagedObject {
    @NSManaged public var uuid: UUID?
    @NSManaged public var date: Date?
    @NSManaged public var weightKg: Double
    @NSManaged public var lengthCm: Double
    @NSManaged public var headCm: Double
    @NSManaged public var createdBy: String?
    @NSManaged public var baby: Baby?
}

// MARK: - Milestone answers

enum MilestoneAnswer: Int16 {
    case unanswered = 0
    case yes = 1
    case notYet = 2
}

// MARK: - Convenience

extension Baby {
    var displayName: String {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? tr("Baby", "طفلي") : trimmed
    }

    var isGirl: Bool { sex != "boy" }
    var birth: Date { birthDate ?? createdAt ?? .now }
    var weeksAtBirth: Int { gestationalWeeks > 0 ? Int(gestationalWeeks) : 40 }
    var age: BabyAge { BabyAge(birthDate: birth, gestationalWeeks: weeksAtBirth) }

    /// Where a measurement taken on `date` sits on the WHO curves, 0–100. Nil when the curves don't apply yet.
    func percentile(_ value: Double, _ measure: GrowthMeasure, on date: Date) -> Double? {
        BabyAge(birthDate: birth, gestationalWeeks: weeksAtBirth, now: date).growthMonths
            .map { WHOGrowth.percentile(value, measure: measure, girl: isGirl, months: $0) }
    }

    /// Returns `make()` and keeps it until the data changes. `count` is the size of the relationship
    /// it comes from, so a record added a moment ago (before Core Data announces it) is never missed.
    private func cached<T>(_ key: String, _ count: Int, _ make: () -> T) -> T {
        guard Thread.isMainThread, let context = managedObjectContext, context.concurrencyType == .mainQueueConcurrencyType else { return make() }
        if let hit = BabyMemo.get(objectID, key, count) as? T { return hit }
        let value = make()
        BabyMemo.set(objectID, key, count, value)
        return value
    }

    var checkList: [MilestoneCheck] {
        cached("checks", checks?.count ?? 0) { (checks as? Set<MilestoneCheck>).map(Array.init) ?? [] }
    }

    private var checksByID: [String: MilestoneCheck] {
        cached("checksByID", checks?.count ?? 0) {
            Dictionary(checkList.compactMap { c in c.milestoneID.map { ($0, c) } }, uniquingKeysWith: { a, _ in a })
        }
    }

    var firstList: [FirstMoment] {
        cached("firsts", firsts?.count ?? 0) {
            ((firsts as? Set<FirstMoment>).map(Array.init) ?? []).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        }
    }

    var momentList: [Moment] {
        cached("moments", moments?.count ?? 0) {
            ((moments as? Set<Moment>).map(Array.init) ?? []).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        }
    }

    var growthList: [GrowthEntry] {
        cached("growth", growth?.count ?? 0) {
            ((growth as? Set<GrowthEntry>).map(Array.init) ?? []).sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
        }
    }

    var toothList: [ToothRecord] {
        cached("teeth", teeth?.count ?? 0) {
            ((teeth as? Set<ToothRecord>).map(Array.init) ?? []).sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
        }
    }

    /// One record per tooth (the earliest, if two parents saved the same tooth).
    var eruptedTeeth: [String: ToothRecord] {
        cached("teethByID", teeth?.count ?? 0) {
            var map: [String: ToothRecord] = [:]
            for record in toothList { if let id = record.toothID, map[id] == nil { map[id] = record } }
            return map
        }
    }

    /// Feeds, diapers and sleep, newest first. Health notes share the same record type
    /// (see `healthList`) and are kept out of the daily basics.
    var logList: [CareLog] {
        cached("basics", logs?.count ?? 0) {
            let basics = Set(CareKind.allCases.map(\.rawValue))
            return allLogs.filter { basics.contains($0.kind ?? "") }
        }
    }

    /// Temperatures, medicines, symptoms and questions for the doctor, newest first.
    var healthList: [CareLog] {
        cached("health", logs?.count ?? 0) {
            let health = Set(HealthKind.allCases.map(\.rawValue))
            return allLogs.filter { health.contains($0.kind ?? "") }
        }
    }

    /// Tastes of solid food, newest first (see `FoodDiary`).
    var foodList: [CareLog] {
        cached("foods", logs?.count ?? 0) { allLogs.filter(\.isFood) }
    }

    private var allLogs: [CareLog] {
        cached("logs", logs?.count ?? 0) {
            ((logs as? Set<CareLog>).map(Array.init) ?? []).sorted { ($0.start ?? .distantPast) > ($1.start ?? .distantPast) }
        }
    }

    func answer(for milestoneID: String) -> MilestoneAnswer {
        MilestoneAnswer(rawValue: check(for: milestoneID)?.status ?? 0) ?? .unanswered
    }

    func check(for milestoneID: String) -> MilestoneCheck? { checksByID[milestoneID] }

    func first(kind: String) -> FirstMoment? {
        firstList.first { $0.kind == kind }
    }

    /// Photos newest-first across firsts and moments — used by the widget and month cards.
    var allPhotos: [(date: Date, data: Data)] {
        var items: [(Date, Data)] = []
        for f in firstList { if let p = f.photo { items.append((f.date ?? .distantPast, p)) } }
        for m in momentList { if let p = m.photo { items.append((m.date ?? .distantPast, p)) } }
        return items.sorted { $0.0 > $1.0 }.map { (date: $0.0, data: $0.1) }
    }
}

extension FirstMoment {
    var catalogItem: FirstKind? { FirstsCatalog.kind(id: kind ?? "") }

    var title: String {
        if let t = customTitle, !t.isEmpty { return t }
        return catalogItem?.title.text ?? tr("A first", "أول مرة")
    }

    var symbol: String { catalogItem?.symbol ?? "sparkles" }
}

// MARK: - Sheet identity

/// Wraps a managed object so it can drive `.sheet(item:)` by its objectID.
struct ObjectSheet<T: NSManagedObject>: Identifiable {
    let object: T
    var id: NSManagedObjectID { object.objectID }
    init(_ object: T) { self.object = object }
}
