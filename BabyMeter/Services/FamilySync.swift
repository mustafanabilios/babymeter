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
            // Never `.main` here: Core Data posts this in the middle of a sync and waits for the observer to return.
            // If the main thread is itself waiting for Core Data at that moment, both wait for ever and iOS ends
            // the app (that was the launch crash of build 134). The handler only hands the news over.
            queue: nil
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
/// CloudKit wakes the app with a silent push when the partner's change arrives. Core Data imports it, this class
/// reads the import from persistent history, and `FamilyInbox` works out what is new: it posts the notification,
/// sets the number on the icon and lists it under the bell. Nothing is sent for the parent's own changes.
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

            var newMoments = Set<NSManagedObjectID>()
            var arrived: [NSManagedObject] = []
            var imported = false
            for tx in transactions where (tx.author ?? "").contains("import") {
                for change in tx.changes ?? [] {
                    imported = true
                    guard change.changeType == .insert, let object = try? context.existingObject(with: change.changedObjectID) else { continue }
                    switch object {
                    case is Moment:
                        newMoments.insert(object.objectID)
                        arrived.append(object)
                    case is FirstMoment, is ToothRecord, is GrowthEntry:
                        arrived.append(object)
                    case let log as CareLog where log.healthKind != nil:
                        arrived.append(object)
                    case let media as MomentMedia:
                        // Photos of a moment that was just created arrive with it, sometimes a little later: only
                        // photos added to an older moment are news. They came from iCloud, so someone else added
                        // them, even when the moment itself is mine.
                        guard let m = media.moment, !newMoments.contains(m.objectID), let id = m.uuid?.uuidString,
                              let added = media.createdAt, let created = m.createdAt, added.timeIntervalSince(created) > 600 else { continue }
                        FamilyMediaLog.add(moment: id)
                    default:
                        break
                    }
                }
            }
            FamilyArrivals.add(arrived)
            if imported { Task { @MainActor in FamilyInbox.shared.scheduleRefresh() } }
        }
    }

    /// Called when iCloud wakes the app: stays awake until the change is in and the notification is out.
    @MainActor
    static func receive(timeout: Duration = .seconds(22)) async {
        let done = Task { @MainActor in
            let events = NotificationCenter.default.notifications(named: NSPersistentCloudKitContainer.eventChangedNotification,
                                                                  object: Persistence.shared.container)
            for await note in events {
                guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey] as? NSPersistentCloudKitContainer.Event,
                      event.type == .import, event.endDate != nil else { continue }
                return
            }
        }
        let limit = Task { try? await Task.sleep(for: timeout); done.cancel() }
        await done.value
        limit.cancel()
        // History, the merge into the screens' data, then the photo for the notification.
        shared.process()
        try? await Task.sleep(for: .seconds(1))
        FamilyInbox.shared.refresh()
        try? await Task.sleep(for: .seconds(1.5))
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
