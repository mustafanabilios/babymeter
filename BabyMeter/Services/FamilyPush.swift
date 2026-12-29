import CloudKit
import CoreData
import UIKit
import UserNotifications

/// Asks iCloud itself to alert this phone when the family's memories change.
///
/// The sync engine only gets silent pushes. iOS delays those, drops them to save battery, and never delivers them to an
/// app that was swiped away, so a parent could find a new photo hours later with no notification. A push with words is
/// sent at high priority and shows even then. When the app does get to run, it fetches the change and replaces this
/// short alert with the full one (who, what, the photo).
enum FamilyPush {
    static let category = "family-cloud"
    private static let prefix = "family-alert-"
    private static let types = ["CD_Moment", "CD_FirstMoment"]
    private static let signatureKey = "family.push.signature", checkedKey = "family.push.checked"

    /// Keeps the alerts in iCloud in step with what is shared. Cheap when nothing changed.
    @MainActor
    static func update() async {
        guard !ScreenshotMode.isActive, ScreenshotMode.realRun == nil else { return }
        let persistence = Persistence.shared
        let babies = ((try? persistence.viewContext.fetch(NSFetchRequest<Baby>(entityName: "Baby"))) ?? []).filter { !$0.isDeleted }
        let joined = babies.filter { persistence.isParticipant($0) }
        let own = babies.filter { !persistence.isParticipant($0) }.map { ($0.objectID, $0.displayName) }
        let container = persistence.container
        // Off the main thread: Core Data may be in the middle of a sync.
        let shared: [(CKRecordZone.ID, String)] = await Task.detached {
            own.compactMap { id, name in
                guard let share = (try? container.fetchShares(matching: [id]))?[id] else { return nil }
                return (share.recordID.zoneID, name)
            }
        }.value

        let signature = ([L10n.code] + joined.map { "in:" + $0.displayName } + shared.map { "out:" + $0.0.zoneName + $0.1 }).joined(separator: "|")
        let defaults = UserDefaults.standard
        let checked = defaults.object(forKey: checkedKey) as? Date ?? .distantPast
        guard signature != defaults.string(forKey: signatureKey) || checked < .now.addingTimeInterval(-3 * 86_400) else { return }
        // Nothing shared, and nothing was before: nothing to ask iCloud.
        if joined.isEmpty, shared.isEmpty, defaults.string(forKey: signatureKey) == nil { return }

        var mine: [CKSubscription] = []
        for (zone, name) in shared {
            for type in types {
                let s = CKRecordZoneSubscription(zoneID: zone, subscriptionID: prefix + type + "-" + zone.zoneName)
                s.recordType = type
                s.notificationInfo = info(name)
                mine.append(s)
            }
        }
        var family: [CKSubscription] = []
        if !joined.isEmpty {
            for type in types {
                let s = CKDatabaseSubscription(subscriptionID: prefix + type)
                s.recordType = type
                s.notificationInfo = info(joined.count == 1 ? joined[0].displayName : nil)
                family.append(s)
            }
        }
        do {
            let cloud = persistence.ckContainer
            try await put(mine, in: cloud.privateCloudDatabase)
            try await put(family, in: cloud.sharedCloudDatabase)
            defaults.set(signature, forKey: signatureKey)
            defaults.set(Date.now, forKey: checkedKey)
        } catch {
            // Tried again the next time the app opens. The silent route keeps working meanwhile.
            print("Family alerts not set up: \(error)")
        }
    }

    private static func info(_ name: String?) -> CKSubscription.NotificationInfo {
        let i = CKSubscription.NotificationInfo()
        i.title = name.map { tr("\($0)'s family", "عائلة \($0)") } ?? tr("Your family", "عائلتك")
        i.alertBody = tr("There's something new in the memories. Open to see it.", "في جديد في الذكريات. افتح التطبيق لتراه.")
        i.soundName = "default"
        i.category = category
        i.collapseIDKey = category
        i.shouldSendContentAvailable = true
        return i
    }

    private static func put(_ wanted: [CKSubscription], in database: CKDatabase) async throws {
        let ids = Set(wanted.map(\.subscriptionID))
        // Only this app's own alerts: the sync engine keeps its subscription in the same place.
        let old = try await database.allSubscriptions().map(\.subscriptionID).filter { $0.hasPrefix(prefix) && !ids.contains($0) }
        guard !wanted.isEmpty || !old.isEmpty else { return }
        let result = try await database.modifySubscriptions(saving: wanted, deleting: old)
        for saved in result.saveResults.values { _ = try saved.get() }
    }

    /// Whether a push is one of these alerts.
    static func isAlert(_ userInfo: [AnyHashable: Any]) -> Bool {
        CKNotification(fromRemoteNotificationDictionary: userInfo)?.subscriptionID?.hasPrefix(prefix) == true
    }

    /// The change is in: its full notification is out (or it was only an edit), so the short alert can go.
    static func withdraw() async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.deliveredNotifications().filter { $0.request.content.categoryIdentifier == category }.map(\.request.identifier)
        if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
    }
}

/// A parent adds a photo and leaves the app right away. Without this, iOS suspends the app before the photo is sent and
/// it only leaves the phone the next time the app is opened. This asks for the time to finish.
@MainActor
enum FamilySender {
    /// When something was last saved in each store, until it is sent.
    private static var waiting: [String: Date] = [:]
    private static var hold = UIBackgroundTaskIdentifier.invalid

    static func saved(in stores: Set<String>) { for s in stores { waiting[s] = .now } }

    static func finishSending() {
        guard hold == .invalid, !pending.isEmpty else { return }
        let app = UIApplication.shared
        hold = app.beginBackgroundTask(withName: "Sending to the family") { release() }
        guard hold != .invalid else { return }
        Task {
            while hold != .invalid, !pending.isEmpty, app.applicationState != .active { try? await Task.sleep(for: .milliseconds(500)) }
            release()
        }
    }

    private static var pending: [String] {
        waiting = waiting.filter { store, date in (SyncStatus.shared.sent(store) ?? .distantPast) < date }
        return Array(waiting.keys)
    }

    private static func release() {
        guard hold != .invalid else { return }
        UIApplication.shared.endBackgroundTask(hold)
        hold = .invalid
    }
}
