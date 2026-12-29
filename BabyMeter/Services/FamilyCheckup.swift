import CloudKit
import CoreData

/// Compares the memories on this phone with the ones in iCloud, asking iCloud directly instead of trusting the sync
/// engine's word. It answers the one question that matters when something is missing: did it leave the other phone?
/// Reads only.
@MainActor
enum FamilyCheckup {
    struct Report: Equatable {
        var inCloud = 0
        var here = 0
        /// In iCloud, not on this phone yet.
        var toReceive = 0
        /// On this phone, not in iCloud: not sent yet, or deleted by someone else and not removed here yet.
        var onlyHere = 0
        var problem: String?
        var matches: Bool { problem == nil && toReceive == 0 && onlyHere == 0 }
    }

    /// Checks, and when something in iCloud hasn't arrived, syncs and checks again.
    static func run(for baby: Baby) async -> Report {
        do {
            guard let zone = await zone(of: baby) else {
                return Report(here: local(baby).count, onlyHere: local(baby).count,
                              problem: tr("\(baby.displayName) hasn't reached iCloud from this phone yet.", "لم تصل بيانات \(baby.displayName) إلى iCloud من هذا الجوال بعد."))
            }
            let cloud = try await memories(in: zone, shared: Persistence.shared.isParticipant(baby))
            if !cloud.isSubset(of: local(baby)) { _ = await FamilyRefresh.run(timeout: .seconds(20)) }
            let here = local(baby)
            return Report(inCloud: cloud.count, here: here.count, toReceive: cloud.subtracting(here).count, onlyHere: here.subtracting(cloud).count)
        } catch {
            return Report(here: local(baby).count, problem: SyncStatus.describe(error))
        }
    }

    private static func local(_ baby: Baby) -> Set<String> {
        Set((baby.momentList.compactMap(\.uuid) + baby.firstList.compactMap(\.uuid)).map(\.uuidString))
    }

    /// Asked off the main thread: Core Data can be in the middle of a sync, and the screens must never wait for it.
    private static func zone(of baby: Baby) async -> CKRecordZone.ID? {
        let id = baby.objectID, container = Persistence.shared.container
        return await Task.detached { container.recordID(for: id)?.zoneID }.value
    }

    private static func memories(in zone: CKRecordZone.ID, shared: Bool) async throws -> Set<String> {
        let cloud = Persistence.shared.ckContainer
        let database = shared ? cloud.sharedCloudDatabase : cloud.privateCloudDatabase
        var found: [CKRecord.ID: String] = [:]
        var token: CKServerChangeToken?
        var more = true
        while more {
            // Only the identifiers: no photos or videos are downloaded.
            let page = try await database.recordZoneChanges(inZoneWith: zone, since: token, desiredKeys: ["CD_uuid"])
            for (id, result) in page.modificationResultsByID {
                guard let record = try? result.get().record, ["CD_Moment", "CD_FirstMoment"].contains(record.recordType),
                      let uuid = record["CD_uuid"] as? String else { continue }
                found[id] = uuid
            }
            for gone in page.deletions { found[gone.recordID] = nil }
            token = page.changeToken
            more = page.moreComing
        }
        return Set(found.values)
    }
}
