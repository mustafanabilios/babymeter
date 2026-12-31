import CoreData
import CloudKit
import ImageIO
import SQLite3
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum AppConfig {
    static let cloudContainerID = "iCloud.com.superapp.babymeterbabygrowthandmilestonbf0d3"
    static let revenueCatKey = "appl_MNQIhuASrIkDPSfvuBUoZYlSmOV"
    static let entitlementID = "premium"
    /// The studio site, with BabyMeter's own pages in English and Arabic.
    private static func site(_ page: String) -> URL {
        URL(string: "https://mnapp.pages.dev/" + (L10n.isArabic ? "ar/" : "") + "babymeter/" + page)!
    }
    static var privacyURL: URL { site("privacy") }
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static var supportURL: URL { site("support") }
    static let appStoreURL = URL(string: "https://apps.apple.com/app/id6804593309")!
}

/// Core Data + CloudKit. Two stores:
/// • private — the family's own data, synced across the owner's devices;
/// • shared  — babies another parent shared with this person.
/// Sharing a Baby shares everything attached to it (firsts, moments, growth, milestones).
final class Persistence {
    // Screenshot runs in the Simulator are unsigned (no iCloud entitlement), so they use memory only.
    static let shared = Persistence(localOnly: ScreenshotMode.isActive)

    let container: NSPersistentCloudKitContainer
    private(set) var privateStore: NSPersistentStore?
    private(set) var sharedStore: NSPersistentStore?

    var viewContext: NSManagedObjectContext { container.viewContext }
    var ckContainer: CKContainer { CKContainer(identifier: AppConfig.cloudContainerID) }

    init(inMemory: Bool = false, localOnly: Bool = false) {
        container = NSPersistentCloudKitContainer(name: "BabyMeter")

        let base = localOnly
            ? FileManager.default.temporaryDirectory.appendingPathComponent("screens-\(UUID().uuidString)", isDirectory: true)
            : NSPersistentContainer.defaultDirectoryURL()
        if localOnly { try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true) }
        let privateDescription = NSPersistentStoreDescription(url: base.appendingPathComponent("babymeter-private.sqlite"))
        let sharedDescription = NSPersistentStoreDescription(url: base.appendingPathComponent("babymeter-shared.sqlite"))

        for (description, scope) in [(privateDescription, CKDatabase.Scope.private), (sharedDescription, .shared)] {
            description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
            description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
            if inMemory {
                description.url = URL(fileURLWithPath: "/dev/null")
            } else if localOnly {
                description.cloudKitContainerOptions = nil
            } else {
                let options = NSPersistentCloudKitContainerOptions(containerIdentifier: AppConfig.cloudContainerID)
                options.databaseScope = scope
                description.cloudKitContainerOptions = options
            }
        }
        if inMemory { sharedDescription.url = URL(fileURLWithPath: "/dev/null/shared") }

        container.persistentStoreDescriptions = inMemory ? [privateDescription] : [privateDescription, sharedDescription]
        container.loadPersistentStores { [weak self] description, error in
            if let error { print("BabyMeter store failed to load: \(error)") }
            guard let self, let url = description.url else { return }
            let store = self.container.persistentStoreCoordinator.persistentStore(for: url)
            if description.cloudKitContainerOptions?.databaseScope == .shared {
                self.sharedStore = store
            } else {
                self.privateStore = store
            }
        }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        container.viewContext.transactionAuthor = "app"
        DataClock.start(container.viewContext)
        try? container.viewContext.setQueryGenerationFrom(.current)

        #if DEBUG
        // Pushes the record types to CloudKit's Development environment once.
        // Deploy them to Production from the CloudKit Console before shipping.
        if !inMemory, !UserDefaults.standard.bool(forKey: "cloudSchemaInitialized") {
            DispatchQueue.global(qos: .utility).async { [container] in
                do {
                    try container.initializeCloudKitSchema(options: [])
                    UserDefaults.standard.set(true, forKey: "cloudSchemaInitialized")
                } catch {
                    print("CloudKit schema init skipped: \(error)")
                }
            }
        }
        #endif
    }

    // MARK: Writing

    func save() {
        let context = viewContext
        guard context.hasChanges else { return }
        let touched = context.insertedObjects.union(context.updatedObjects).union(context.deletedObjects)
        do {
            try context.save()
            // Read after saving: a new object's store is only on its permanent identifier.
            let stores = Set(touched.compactMap { $0.objectID.persistentStore?.identifier })
            Task { @MainActor in FamilySender.saved(in: stores) }
        } catch {
            print("Save failed: \(error)")
            context.rollback()
            // Usually a full phone. Losing a memory quietly is the worst thing this app could do.
            Task { @MainActor in AppState.shared.saveFailed = true }
        }
    }

    func newBaby() -> Baby {
        let baby = Baby(context: viewContext)
        if let privateStore { viewContext.assign(baby, to: privateStore) }
        baby.uuid = UUID()
        baby.createdAt = .now
        baby.gestationalWeeks = 40
        return baby
    }

    /// Creates a child object in the same store as its baby (required for shared babies).
    func make<T: NSManagedObject>(_ type: T.Type, for baby: Baby) -> T {
        // Entity names match class names (Moment, FirstMoment, GrowthEntry, MilestoneCheck).
        let object = NSEntityDescription.insertNewObject(forEntityName: String(describing: type), into: viewContext) as! T
        if let store = baby.objectID.persistentStore {
            viewContext.assign(object, to: store)
        }
        return object
    }

    func delete(_ object: NSManagedObject) {
        viewContext.delete(object)
        save()
    }

    // MARK: Sharing between parents

    func existingShare(for baby: Baby) -> CKShare? {
        guard let shares = try? container.fetchShares(matching: [baby.objectID]) else { return nil }
        return shares[baby.objectID]
    }

    func isShared(_ baby: Baby) -> Bool {
        if baby.objectID.persistentStore == sharedStore { return true }
        return existingShare(for: baby) != nil
    }

    /// True when this device is a participant (the baby was shared *with* us).
    func isParticipant(_ baby: Baby) -> Bool {
        sharedStore != nil && baby.objectID.persistentStore == sharedStore
    }

    /// Which of the two stores a baby lives in, as the sync engine names it in its events.
    func storeID(of baby: Baby) -> String? { baby.objectID.persistentStore?.identifier }

    /// The stores that hold a baby on this phone: the ones worth waiting for when syncing.
    func storesInUse() -> Set<String> {
        let babies = (try? viewContext.fetch(NSFetchRequest<Baby>(entityName: "Baby"))) ?? []
        return Set(babies.compactMap(storeID))
    }

    func canEdit(_ object: NSManagedObject) -> Bool {
        container.canUpdateRecord(forManagedObjectWith: object.objectID)
    }

    /// Creates (or repairs) the family share for a baby and returns its invite link.
    ///
    /// The share is link-based: anyone the parent sends the link to (by WhatsApp, Messages, email)
    /// can join with their own iCloud account and add memories too. The title and photo are saved
    /// on the share itself, so the invite never shows up as an empty, untitled item.
    func shareBaby(_ baby: Baby, inviter: String) async throws -> (CKShare, CKContainer) {
        var share: CKShare
        if let existing = existingShare(for: baby) {
            share = existing
            // After "Stop sharing", this phone can still hold the old share for a while. Its link opens nothing.
            if share.url != nil {
                do { _ = try await ckContainer.privateCloudDatabase.record(for: share.recordID) }
                catch let error as CKError where error.code == .unknownItem || error.code == .zoneNotFound {
                    _ = await FamilyRefresh.run(timeout: .seconds(20))
                    guard existingShare(for: baby) == nil else { throw ShareProblem.stillStopping }
                    share = try await container.share([baby], to: nil).1
                } catch { /* offline: the link that is here is most likely fine */ }
            }
        } else {
            let (_, created, _) = try await container.share([baby], to: nil)
            share = created
        }
        guard let store = privateStore else { return (share, ckContainer) }
        // A share made while the iCloud schema was missing can sit on this phone without a link.
        // Ask iCloud for its copy first; if it has none yet, save it again below so iCloud issues one.
        if share.url == nil,
           let server = try? await ckContainer.privateCloudDatabase.record(for: share.recordID) as? CKShare,
           server.url != nil {
            share = server
        }
        let title = tr("\(baby.displayName) on BabyMeter", "\(baby.displayName) على بيبي ميتر")
        let needsUpdate = share.url == nil
            || share.publicPermission != .readWrite
            || (share[CKShare.SystemFieldKey.title] as? String) != title
            || share[CKShare.SystemFieldKey.thumbnailImageData] == nil
        if needsUpdate {
            share.publicPermission = .readWrite
            share[CKShare.SystemFieldKey.title] = title as CKRecordValue
            share[CKShare.SystemFieldKey.shareType] = "com.superapp.babymeter.baby" as CKRecordValue
            if let data = baby.photo.flatMap({ ImageTools.jpeg($0, maxSide: 300) }) {
                share[CKShare.SystemFieldKey.thumbnailImageData] = data as CKRecordValue
            }
            share = try await container.persistUpdatedShare(share, in: store)
        }
        UserDefaults.standard.set(inviter, forKey: "family.inviter")
        return (share, ckContainer)
    }

    enum ShareProblem: LocalizedError {
        case stillStopping
        var errorDescription: String? {
            tr("iCloud is still turning off the old sharing. Try again in a few minutes.", "ما زال iCloud يوقف المشاركة القديمة. حاول مجددًا بعد بضع دقائق.")
        }
    }

    /// Ends sharing for a baby the owner shared. The owner keeps every memory; partners lose access.
    func stopSharing(_ baby: Baby) async throws {
        guard let share = existingShare(for: baby) else { return }
        _ = try await ckContainer.privateCloudDatabase.deleteRecord(withID: share.recordID)
    }

    func acceptShare(_ metadata: CKShare.Metadata) {
        guard let sharedStore else { return }
        container.acceptShareInvitations(from: [metadata], into: sharedStore) { _, error in
            if let error { print("Accepting share failed: \(error)") }
            let message = error.map(SyncStatus.describe)
            let joinedZone: String? = error == nil ? metadata.share.recordID.zoneID.zoneName : nil
            Task { @MainActor in
                SyncStatus.shared.lastShareError = message
                NotificationCenter.default.post(name: .babyMeterShareAccepted, object: joinedZone)
            }
        }
    }

    func purgeStoppedShare(_ share: CKShare) {
        guard let sharedStore else { return }
        container.purgeObjectsAndRecordsInZone(with: share.recordID.zoneID, in: sharedStore) { _, _ in }
    }

    // MARK: Previews / tests

    static let preview: Persistence = {
        let p = Persistence(inMemory: true)
        let baby = p.newBaby()
        baby.name = "Mia"
        baby.sex = "girl"
        baby.birthDate = Calendar.current.date(byAdding: .day, value: -108, to: .now)
        p.save()
        return p
    }()
}

extension Notification.Name {
    static let babyMeterShareAccepted = Notification.Name("babyMeterShareAccepted")
}

// MARK: - Images

enum ImageTools {
    /// The format every photo is stored in: downscaled once, straight from the original file
    /// (no full-size decode), then saved as HEIC — about half the size of a JPEG at the same
    /// visual quality. Location data and other metadata are dropped on the way.
    /// Falls back to JPEG if HEIC encoding isn't available.
    static func compressed(_ data: Data, maxSide: CGFloat = 2048, quality: CGFloat = 0.62) -> Data? {
        guard let image = downscaled(data, maxSide: maxSide) else { return nil }
        return compressed(image, quality: quality)
    }

    static func compressed(_ image: CGImage, quality: CGFloat = 0.62) -> Data? {
        heic(image, quality: quality) ?? UIImage(cgImage: image).jpegData(compressionQuality: min(0.9, quality + 0.2))
    }

    /// Reads at most `maxSide` pixels from the file, upright, without decoding the full image.
    static func downscaled(_ data: Data, maxSide: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func heic(_ image: CGImage, quality: CGFloat) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.heic.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    /// Downscales and re-encodes a photo as JPEG (for share sheets and widgets).
    static func jpeg(_ data: Data, maxSide: CGFloat, quality: CGFloat = 0.82) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        return jpeg(image, maxSide: maxSide, quality: quality)
    }

    static func jpeg(_ image: UIImage, maxSide: CGFloat, quality: CGFloat = 0.82) -> Data? {
        let size = image.size
        let scale = min(1, maxSide / max(size.width, size.height, 1))
        let target = CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return rendered.jpegData(compressionQuality: quality)
    }

    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 140 * 1024 * 1024
        return c
    }()

    static func cacheID(_ data: Data?, key: String, maxSide: CGFloat) -> String {
        "\(key)-\(Int(maxSide))-\(data?.count ?? 0)"
    }

    /// The picture if it is already decoded. Never decodes, so it is safe to call from a view's body.
    static func cached(_ id: String) -> UIImage? { cache.object(forKey: id as NSString) }

    /// Decoded, size-limited image, cached per object. Decodes right here, so it belongs in
    /// renderers (posters, cards, films); on screen use `StoredPhoto`, which decodes in the background.
    static func thumbnail(for data: Data?, key: String, maxSide: CGFloat = 900) -> UIImage? {
        guard let data else { return nil }
        let id = cacheID(data, key: key, maxSide: maxSide)
        if let hit = cached(id) { return hit }
        return decode(data, id: id, maxSide: maxSide)
    }

    /// The same picture, decoded on a background thread. At most a few at once, so a screen full of
    /// photos never starves the CPU that is drawing the scroll.
    static func loadThumbnail(for data: Data, key: String, maxSide: CGFloat) async -> UIImage? {
        let id = cacheID(data, key: key, maxSide: maxSide)
        if let hit = cached(id) { return hit }
        return await withCheckedContinuation { continuation in
            decodeQueue.addOperation { continuation.resume(returning: cached(id) ?? decode(data, id: id, maxSide: maxSide)) }
        }
    }

    private static let decodeQueue: OperationQueue = {
        let q = OperationQueue()
        q.name = "babymeter.photos"
        q.maxConcurrentOperationCount = 2
        q.qualityOfService = .userInitiated
        return q
    }()

    private static func decode(_ data: Data, id: String, maxSide: CGFloat) -> UIImage? {
        // `maxSide` is the width a frame needs; a portrait photo filling it is taller.
        guard let cg = downscaled(data, maxSide: maxSide * 1.34) else { return nil }
        let image = UIImage(cgImage: cg)
        cache.setObject(image, forKey: id as NSString, cost: cg.bytesPerRow * cg.height)
        return image
    }
}

/// A photo kept in the family's data, shown without ever blocking the screen: drawn at once if it is
/// already decoded, otherwise the placeholder shows and the photo fades in when it is ready.
struct StoredPhoto<Placeholder: View>: View {
    let data: Data?
    let key: String
    let maxSide: CGFloat
    @ViewBuilder var placeholder: () -> Placeholder

    @State private var loaded: (id: String, image: UIImage)?

    var body: some View {
        let id = ImageTools.cacheID(data, key: key, maxSide: maxSide)
        // While a new size or version loads, the picture already on screen stays.
        let image = ImageTools.cached(id) ?? loaded?.image
        ZStack {
            if data != nil, let image {
                Image(uiImage: image).resizable().scaledToFill()
                    .transition(.opacity)
            } else {
                placeholder()
            }
        }
        .task(id: id) {
            guard let data, loaded?.id != id else { return }
            if let hit = ImageTools.cached(id) { loaded = (id, hit); return }
            guard let ready = await ImageTools.loadThumbnail(for: data, key: key, maxSide: maxSide), !Task.isCancelled else { return }
            if loaded == nil {
                withAnimation(.easeOut(duration: 0.18)) { loaded = (id, ready) }
            } else {
                loaded = (id, ready)
            }
        }
    }
}

extension NSManagedObject {
    var cacheKey: String { objectID.uriRepresentation().absoluteString }
}

// MARK: - Importing BabyMeter 1.x data

/// Version 1 stored data with SwiftData in `default.store`. On first launch of 2.0 we
/// read the babies (and their moments) straight from that SQLite file, so existing
/// parents land on their baby instead of starting over.
enum LegacyImporter {
    private static let doneKey = "legacyImportV1Done"

    @discardableResult
    static func importIfNeeded(into persistence: Persistence) -> Bool {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: doneKey) else { return false }
        defaults.set(true, forKey: doneKey)

        let url = URL.applicationSupportDirectory.appendingPathComponent("default.store")
        guard FileManager.default.fileExists(atPath: url.path) else { return false }

        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else { return false }
        defer { sqlite3_close(db) }

        let babyColumns = columns(in: "ZBABY", db: db)
        guard babyColumns.contains("ZNAME"), babyColumns.contains("ZDATEOFBIRTH") else { return false }

        var select = "SELECT ZNAME, ZDATEOFBIRTH"
        select += babyColumns.contains("ZSEX") ? ", ZSEX" : ", NULL"
        select += babyColumns.contains("ZGESTATIONALAGEWEEKS") ? ", ZGESTATIONALAGEWEEKS" : ", NULL"
        select += babyColumns.contains("ZAVATARIMAGEDATA") ? ", ZAVATARIMAGEDATA" : ", NULL"
        select += babyColumns.contains("ZID") ? ", ZID" : ", NULL"
        select += " FROM ZBABY"

        var imported: [(baby: Baby, legacyID: Data?)] = []
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, select, -1, &statement, nil) == SQLITE_OK else { return false }
        while sqlite3_step(statement) == SQLITE_ROW {
            let baby = persistence.newBaby()
            baby.name = text(statement, 0)
            baby.birthDate = Date(timeIntervalSinceReferenceDate: sqlite3_column_double(statement, 1))
            baby.sex = text(statement, 2) == "male" ? "boy" : "girl"
            if sqlite3_column_type(statement, 3) != SQLITE_NULL {
                let weeks = Int(sqlite3_column_int(statement, 3))
                baby.gestationalWeeks = Int16(weeks > 20 && weeks < 45 ? weeks : 40)
            }
            if let avatar = blob(statement, 4) { baby.photo = ImageTools.compressed(avatar, maxSide: 1600) }
            imported.append((baby, blob(statement, 5)))
        }
        sqlite3_finalize(statement)
        guard !imported.isEmpty else { return false }

        let momentColumns = columns(in: "ZTIMELINEMOMENT", db: db)
        if momentColumns.contains("ZBABYID"), momentColumns.contains("ZDATE") {
            var sql = "SELECT ZBABYID, ZDATE"
            sql += momentColumns.contains("ZTITLE") ? ", ZTITLE" : ", NULL"
            sql += momentColumns.contains("ZTEXT") ? ", ZTEXT" : ", NULL"
            sql += momentColumns.contains("ZLEGACYPHOTODATA") ? ", ZLEGACYPHOTODATA" : ", NULL"
            sql += " FROM ZTIMELINEMOMENT"
            if momentColumns.contains("ZISHIDDEN") { sql += " WHERE ZISHIDDEN = 0 OR ZISHIDDEN IS NULL" }
            var rows: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &rows, nil) == SQLITE_OK {
                while sqlite3_step(rows) == SQLITE_ROW {
                    let babyID = blob(rows, 0)
                    let owner = imported.first { $0.legacyID != nil && $0.legacyID == babyID }?.baby ?? imported[0].baby
                    let moment = persistence.make(Moment.self, for: owner)
                    moment.uuid = UUID()
                    moment.baby = owner
                    moment.date = Date(timeIntervalSinceReferenceDate: sqlite3_column_double(rows, 1))
                    moment.createdAt = .now
                    let title = text(rows, 2) ?? ""
                    let body = text(rows, 3) ?? ""
                    moment.note = [title, body].filter { !$0.isEmpty }.joined(separator: "\n")
                    if let photo = blob(rows, 4), !photo.isEmpty { moment.photo = ImageTools.compressed(photo) }
                }
            }
            sqlite3_finalize(rows)
        }

        persistence.save()
        return true
    }

    private static func columns(in table: String, db: OpaquePointer) -> Set<String> {
        var result = Set<String>()
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table))", -1, &statement, nil) == SQLITE_OK else { return result }
        while sqlite3_step(statement) == SQLITE_ROW {
            if let name = text(statement, 1) { result.insert(name) }
        }
        sqlite3_finalize(statement)
        return result
    }

    private static func text(_ statement: OpaquePointer?, _ index: Int32) -> String? {
        guard let raw = sqlite3_column_text(statement, index) else { return nil }
        return String(cString: raw)
    }

    private static func blob(_ statement: OpaquePointer?, _ index: Int32) -> Data? {
        let count = Int(sqlite3_column_bytes(statement, index))
        guard count > 0, let pointer = sqlite3_column_blob(statement, index) else { return nil }
        return Data(bytes: pointer, count: count)
    }
}
