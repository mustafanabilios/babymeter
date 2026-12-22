import CoreData
import CloudKit
import Observation
import UserNotifications

/// What the sync engine is doing, so Family & settings can say it plainly
/// ("Up to date", or the real iCloud error) instead of failing silently.
@MainActor
@Observable
final class SyncStatus {
    static let shared = SyncStatus()

    private(set) var lastSuccess: Date?
    private(set) var lastError: String?
    var lastShareError: String?
    /// The last time this phone sent its changes to iCloud, and the last time it received the family's.
    private(set) var lastSent: Date?
    private(set) var lastReceived: Date?

    private var observer: NSObjectProtocol?

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification,
            object: Persistence.shared.container,
            queue: .main
        ) { note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event, event.endDate != nil else { return }
            let error = event.error.map(SyncStatus.describe)
            let end = event.endDate
            let isSetup = event.type == .setup
            let kind = event.type
            Task { @MainActor in
                if let error {
                    SyncStatus.shared.lastError = error
                } else if !isSetup {
                    SyncStatus.shared.lastSuccess = end
                    SyncStatus.shared.lastError = nil
                    if kind == .export { SyncStatus.shared.lastSent = end }
                    if kind == .import { SyncStatus.shared.lastReceived = end }
                }
            }
        }
    }

    nonisolated static func describe(_ error: Error) -> String {
        let ck = error as? CKError ?? (error as NSError).userInfo[NSUnderlyingErrorKey] as? CKError
        switch ck?.code {
        case .notAuthenticated: return tr("Sign in to iCloud in the Settings app to sync.", "سجّل الدخول إلى iCloud من تطبيق الإعدادات للمزامنة.")
        case .quotaExceeded: return tr("Your iCloud storage is full.", "مساحة iCloud ممتلئة.")
        case .networkUnavailable, .networkFailure: return tr("Waiting for the internet.", "بانتظار الاتصال بالإنترنت.")
        case .participantMayNeedVerification: return tr("Open the invite link again to confirm your iCloud account.", "افتح رابط الدعوة مرة أخرى لتأكيد حساب iCloud.")
        default:
            let text = (error as NSError).localizedDescription
            return text.isEmpty ? tr("iCloud sync paused. It will retry on its own.", "توقفت مزامنة iCloud مؤقتًا وستعيد المحاولة تلقائيًا.") : text
        }
    }
}

/// Tells each parent, right away, when the other one adds something for the baby they share.
///
/// CloudKit wakes the app with a silent push when the partner's change arrives. Core Data imports it,
/// and this class reads the import from persistent history and posts one calm local notification:
/// "Rafeef added a moment for Osama: First steps". Nothing is sent for the parent's own changes,
/// and nothing for babies that aren't shared.
final class FamilyActivity: @unchecked Sendable {
    static let shared = FamilyActivity()

    private let tokenKey = "family.historyToken"
    private let lock = NSLock()
    private var started = false
    private var running = false
    private var again = false

    /// The name this parent saves memories under ("Mustafa", "Mom"…), kept in sync by the app.
    static var myAuthor: String {
        get { UserDefaults.standard.string(forKey: "family.myAuthor") ?? "" }
        set {
            UserDefaults.standard.set(newValue, forKey: "family.myAuthor")
            var names = UserDefaults.standard.stringArray(forKey: "family.myAuthors") ?? []
            if !newValue.isEmpty, !names.contains(newValue) {
                names.append(newValue)
                UserDefaults.standard.set(Array(names.suffix(12)), forKey: "family.myAuthors")
            }
        }
    }

    /// Every name this parent has saved under on this phone (it changes with the app's language and in Settings).
    static var myNames: Set<String> {
        Set((UserDefaults.standard.stringArray(forKey: "family.myAuthors") ?? []) + [myAuthor])
    }

    func start() {
        // NSLock isn't recursive: release it before `process()` takes it again.
        lock.lock()
        if started { lock.unlock(); return }
        started = true
        lock.unlock()
        NotificationCenter.default.addObserver(forName: .NSPersistentStoreRemoteChange,
                                               object: Persistence.shared.container.persistentStoreCoordinator,
                                               queue: nil) { [weak self] _ in self?.process() }
        process()
    }

    private func process() {
        lock.lock()
        if running { again = true; lock.unlock(); return }
        running = true
        lock.unlock()

        let persistence = Persistence.shared
        let context = persistence.container.newBackgroundContext()
        context.perform { [self] in
            defer {
                lock.lock()
                running = false
                let repeatRun = again
                again = false
                lock.unlock()
                if repeatRun { process() }
            }
            guard let token = loadToken() else {
                // First run: start from now, so nobody gets notified about old history.
                saveToken(persistence.container.persistentStoreCoordinator.currentPersistentHistoryToken(fromStores: nil))
                return
            }
            let request = NSPersistentHistoryChangeRequest.fetchHistory(after: token)
            guard let result = try? context.execute(request) as? NSPersistentHistoryResult,
                  let transactions = result.result as? [NSPersistentHistoryTransaction], let last = transactions.last else { return }
            saveToken(last.token)

            let ownerShares = persistence.privateStore.flatMap { try? persistence.container.fetchShares(in: $0) } ?? []
            var items: [Item] = []
            var insertedMoments = Set<NSManagedObjectID>()
            for tx in transactions where (tx.author ?? "").contains("import") {
                for change in tx.changes ?? [] {
                    let entity = change.changedObjectID.entity.name ?? ""
                    let isInsert = change.changeType == .insert
                    let isMilestoneYes = change.changeType == .update && entity == "MilestoneCheck"
                        && (change.updatedProperties?.contains { $0.name == "status" } ?? false)
                    guard isInsert || isMilestoneYes else { continue }
                    guard let object = try? context.existingObject(with: change.changedObjectID) else { continue }
                    if entity == "Moment" { insertedMoments.insert(object.objectID) }
                    if let item = describe(object, sharedStore: persistence.sharedStore, ownerHasShares: !ownerShares.isEmpty,
                                           insertedMoments: insertedMoments) {
                        items.append(item)
                    }
                }
            }
            post(items)
        }
    }

    // MARK: Describing a change

    private struct Item {
        let baby: String
        let author: String?
        let text: String
        let babyURI: String
        /// Where tapping the notification leads: "memories", "visit" or "inbox".
        var tab = "memories"
    }

    private func describe(_ object: NSManagedObject, sharedStore: NSPersistentStore?, ownerHasShares: Bool,
                          insertedMoments: Set<NSManagedObjectID>) -> Item? {
        let me = FamilyActivity.myAuthor
        func babyOf(_ o: NSManagedObject) -> Baby? { o.value(forKey: "baby") as? Baby }
        func by(_ o: NSManagedObject) -> String? {
            let name = (o.value(forKey: "createdBy") as? String)?.trimmingCharacters(in: .whitespaces)
            return name?.isEmpty == false ? name : nil
        }
        func isSharedBaby(_ b: Baby) -> Bool {
            (sharedStore != nil && b.objectID.persistentStore == sharedStore) || ownerHasShares
        }

        switch object {
        case let m as Moment:
            guard let b = m.baby, isSharedBaby(b), let who = by(m), who != me else { return nil }
            let note = (m.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let text = note.isEmpty
                ? tr("\(who) added a new moment", "\(who) أضاف لحظة جديدة")
                : tr("\(who) added a moment: \(note.prefix(70))", "\(who) أضاف لحظة: \(note.prefix(70))")
            return Item(baby: b.displayName, author: who, text: text, babyURI: b.objectID.uriRepresentation().absoluteString)

        case let media as MomentMedia:
            // Photos of a moment that was just created arrive with it, sometimes a little later: only
            // photos added to an older moment are news. It came from iCloud, so someone else added it,
            // even when the moment itself is mine.
            guard let m = media.moment, !insertedMoments.contains(m.objectID), let b = m.baby, isSharedBaby(b),
                  let added = media.createdAt, let created = m.createdAt, added.timeIntervalSince(created) > 600 else { return nil }
            if let id = m.uuid?.uuidString { FamilyMediaLog.add(moment: id) }
            let isVideo = media.kind == "video"
            let text = isVideo ? tr("A new video was added to a moment", "أُضيف فيديو جديد إلى لحظة")
                               : tr("A new photo was added to a moment", "أُضيفت صورة جديدة إلى لحظة")
            return Item(baby: b.displayName, author: nil, text: text, babyURI: b.objectID.uriRepresentation().absoluteString)

        case let f as FirstMoment:
            guard let b = f.baby, isSharedBaby(b), let who = by(f), who != me else { return nil }
            let title = f.kind.flatMap(FirstsCatalog.kind(id:))?.title.text ?? tr("a first", "أول مرة")
            return Item(baby: b.displayName, author: who, text: tr("\(who) saved \(title)", "\(who) حفظ «\(title)»"),
                        babyURI: b.objectID.uriRepresentation().absoluteString)

        case let t as ToothRecord:
            guard let b = t.baby, isSharedBaby(b), let who = by(t), who != me else { return nil }
            return Item(baby: b.displayName, author: who, text: tr("\(who) saved a new tooth 🦷", "\(who) سجّل سنًّا جديدًا 🦷"),
                        babyURI: b.objectID.uriRepresentation().absoluteString)

        case let g as GrowthEntry:
            guard let b = g.baby, isSharedBaby(b), let who = by(g), who != me else { return nil }
            return Item(baby: b.displayName, author: who, text: tr("\(who) added a new measurement", "\(who) أضاف قياسًا جديدًا"),
                        babyURI: b.objectID.uriRepresentation().absoluteString)

        case let log as CareLog:
            // Health notes only (feeds and diapers would be too many): so the other parent knows
            // a medicine was given, or a fever was taken, without asking.
            guard let kind = log.healthKind, let b = log.baby, isSharedBaby(b), let who = by(log), who != me else { return nil }
            let time = (log.start ?? .now).formatted(date: .omitted, time: .shortened)
            let text: String
            switch kind {
            case .medicine: text = tr("\(who) gave \(log.healthTitle) at \(time)", "\(who) أعطى \(log.healthTitle) الساعة \(time)")
            case .temperature: text = tr("\(who) took a temperature: \(log.healthTitle) at \(time)", "\(who) قاس الحرارة: \(log.healthTitle) الساعة \(time)")
            case .symptom: text = tr("\(who) noted: \(log.healthTitle)", "\(who) سجّل: \(log.healthTitle)")
            case .question: text = tr("\(who) added a question for the doctor", "\(who) أضاف سؤالًا للطبيب")
            }
            return Item(baby: b.displayName, author: who, text: text, babyURI: b.objectID.uriRepresentation().absoluteString, tab: "visit")

        case let c as MilestoneCheck:
            guard c.status == MilestoneAnswer.yes.rawValue, let b = c.baby, isSharedBaby(b),
                  let id = c.milestoneID, let milestone = Milestones.milestone(id: id) else { return nil }
            return Item(baby: b.displayName, author: nil, text: tr("New milestone: \(milestone.text.text)", "مهارة جديدة: \(milestone.text.text)"),
                        babyURI: b.objectID.uriRepresentation().absoluteString)

        default:
            return nil
        }
    }

    // MARK: Posting

    private func post(_ items: [Item]) {
        guard !items.isEmpty else { return }
        let grouped = Dictionary(grouping: items, by: \.babyURI)
        for (uri, list) in grouped {
            guard let first = list.first else { continue }
            let content = UNMutableNotificationContent()
            content.title = first.baby
            if list.count == 1 {
                content.body = first.text
            } else {
                let who = list.compactMap(\.author).first
                content.body = who.map { tr("\($0) added \(list.count) new things — \(first.text)", "\($0) أضاف \(list.count) أشياء جديدة — \(first.text)") }
                    ?? tr("\(list.count) new things — \(first.text)", "\(list.count) أشياء جديدة — \(first.text)")
            }
            content.sound = .default
            content.threadIdentifier = "family-\(uri)"
            content.userInfo = ["babyURI": uri, "tab": list.count == 1 ? first.tab : "inbox"]
            let request = UNNotificationRequest(identifier: "family-\(UUID().uuidString)", content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }

    // MARK: Token

    private func loadToken() -> NSPersistentHistoryToken? {
        guard let data = UserDefaults.standard.data(forKey: tokenKey) else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSPersistentHistoryToken.self, from: data)
    }

    private func saveToken(_ token: NSPersistentHistoryToken?) {
        guard let token, let data = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true) else { return }
        UserDefaults.standard.set(data, forKey: tokenKey)
    }
}
