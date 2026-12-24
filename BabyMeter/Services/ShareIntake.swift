import CoreData
import SwiftUI

/// Files what the parent added from another app's share sheet (see ShareKit), and keeps the sheet informed.
@MainActor
enum ShareIntake {
    private static var running = false
    private static var observer: NSObjectProtocol?
    private static var pending: Task<Void, Never>?
    private static var lastContext: ShareContext?

    private static var isOff: Bool { ScreenshotMode.isActive && !ScreenshotMode.checksSharing }

    // MARK: What the sheet needs to know

    /// Keeps the sheet's babies, saved firsts and plan up to date from launch on.
    static func start() {
        guard observer == nil, !isOff else { return }
        observer = NotificationCenter.default.addObserver(forName: .babyMeterDataChanged, object: nil, queue: nil) { _ in
            Task { @MainActor in inform(after: .seconds(1.5)) }
        }
        inform(after: .seconds(1))
    }

    static func inform(after delay: Duration = .zero) {
        guard !isOff else { return }
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            let babies = allBabies()
            guard !babies.isEmpty, AppState.shared.hasOnboarded || ScreenshotMode.isActive else {
                if babies.isEmpty { ShareBox.clearContext(); lastContext = nil }
                return
            }
            let premium = PlusStore.shared.isPremium || (ScreenshotMode.checksSharing && ScreenshotMode.filmStyle != "free")
            let chosen = babies.first { uri($0) == AppState.shared.selectedBabyURI } ?? babies[0]
            let context = ShareContext(
                babies: babies.map { b in
                    let used = b.firstList.filter { $0.photo != nil }.count + b.momentList.filter { $0.photo != nil }.count
                    return .init(id: id(b), name: b.displayName, birth: b.birth,
                                 firstsWithPhoto: b.firstList.filter { $0.photo != nil }.compactMap(\.kind).sorted(),
                                 photosLeft: premium ? nil : max(0, PhotoAllowance.freeLimit - used))
                },
                current: id(chosen), language: L10n.code, isPremium: premium)
            guard context != lastContext else { return }
            lastContext = context
            ShareBox.saveContext(context)
        }
    }

    private static func allBabies() -> [Baby] {
        let request = NSFetchRequest<Baby>(entityName: "Baby")
        request.sortDescriptors = [NSSortDescriptor(key: "createdAt", ascending: true)]
        return ((try? Persistence.shared.viewContext.fetch(request)) ?? []).filter { !$0.isDeleted }
    }

    private static func uri(_ b: Baby) -> String { b.objectID.uriRepresentation().absoluteString }
    private static func id(_ b: Baby) -> String { b.uuid?.uuidString ?? uri(b) }

    // MARK: Filing

    /// Saves everything waiting. Videos need the screen's encoder, so in the background they wait for the app to open.
    static func run(background: Bool = false) async {
        guard !running, !isOff else { return }
        running = true
        defer { running = false }
        ShareBox.sweep()
        let waiting = ShareBox.waiting()
        guard !waiting.isEmpty else { return }
        let babies = allBabies()
        var newest: (item: SharedItem, baby: Baby)?
        for (item, folder) in waiting {
            if background, item.files.contains(where: \.isVideo) { continue }
            // The baby may still be on its way from iCloud: then this waits too.
            guard let baby = babies.first(where: { id($0) == item.baby || uri($0) == item.baby }) ?? (babies.count == 1 ? babies[0] : nil) else { continue }
            if await file(item, folder, for: baby) { newest = (item, baby) }
        }
        guard let newest else { return }
        Persistence.shared.save()
        WidgetBridge.update(baby: newest.baby, isPremium: PlusStore.shared.isPremium)
        inform()
        if !background { show(newest.item, newest.baby) }
    }

    /// Returns true when it was added and its files can go.
    private static func file(_ item: SharedItem, _ folder: URL, for baby: Baby) async -> Bool {
        // Added before, and the app was closed before the folder could be cleared.
        if baby.momentList.contains(where: { $0.uuid == item.id }) || baby.firstList.contains(where: { $0.uuid == item.id }) {
            ShareBox.discard(folder)
            return false
        }
        var drafts: [MediaDraft] = []
        var missing = false
        for f in item.files {
            let url = folder.appendingPathComponent(f.name)
            var draft = await media(url, isVideo: f.isVideo)
            if draft == nil, f.isVideo {
                // The encoder can be busy for a moment, right after the app opens.
                try? await Task.sleep(for: .seconds(1.5))
                draft = await media(url, isVideo: true)
            }
            if let draft { drafts.append(draft) } else { missing = true }
        }
        // A file that can't be read gets three chances (low space, an interrupted encoder), then the rest goes in without it.
        if missing {
            let key = "share.tries." + item.id.uuidString
            let tries = UserDefaults.standard.integer(forKey: key) + 1
            UserDefaults.standard.set(tries, forKey: key)
            if tries < 3 { return false }
            UserDefaults.standard.removeObject(forKey: key)
            if drafts.isEmpty { ShareBox.discard(folder); return false }
        }
        guard !baby.isDeleted, baby.managedObjectContext != nil else { return false }

        if let kind = item.first {
            addFirst(item, kind, drafts[0], for: baby)
            // The book keeps a still; the video itself becomes a moment.
            if drafts[0].kind == .video { addMoment(UUID(), item, drafts, note: title(item, kind), for: baby) }
        } else {
            // A video leads the moment, as when it is added in the app.
            addMoment(item.id, item, drafts.filter { $0.kind == .video } + drafts.filter { $0.kind == .photo }, note: item.note, for: baby)
        }
        Persistence.shared.save()
        ShareBox.discard(folder)
        baby.objectWillChange.send()
        return true
    }

    private static func title(_ item: SharedItem, _ kind: String) -> String {
        let name = item.customTitle ?? FirstsCatalog.kind(id: kind)?.title.text ?? ""
        return item.note.isEmpty ? name : "\(name)\n\(item.note)"
    }

    private static func media(_ url: URL, isVideo: Bool) async -> MediaDraft? {
        if isVideo {
            // `prepare` removes the file it is given, and the original must survive a failure.
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension)
            guard (try? FileManager.default.copyItem(at: url, to: copy)) != nil else { return nil }
            defer { try? FileManager.default.removeItem(at: copy) }
            do {
                let v = try await VideoTools.prepare(url: copy)
                return MediaDraft(kind: .video, data: v.data, still: v.poster, duration: v.duration, existing: nil)
            } catch {
                print("Shared video couldn't be prepared: \(error)")
                return nil
            }
        }
        let photo = await Task.detached(priority: .userInitiated) { () -> Data? in
            guard let raw = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
            return ImageTools.compressed(raw)
        }.value
        return photo.map { MediaDraft(kind: .photo, data: $0, still: $0, duration: 0, existing: nil) }
    }

    private static func addFirst(_ item: SharedItem, _ kind: String, _ draft: MediaDraft, for baby: Baby) {
        let p = Persistence.shared
        // A first saved earlier without a photo gets this one.
        let earlier = kind == "custom" ? nil : baby.firstList.first { $0.kind == kind && $0.photo == nil }
        let first = earlier ?? p.make(FirstMoment.self, for: baby)
        if earlier == nil {
            first.uuid = item.id
            first.createdAt = item.createdAt
            first.createdBy = AppState.shared.displayAuthor
            first.baby = baby
            first.kind = kind == "custom" ? "custom-\(item.id.uuidString.prefix(8))" : kind
            first.customTitle = item.customTitle
            first.date = item.date
            AppState.shared.firstsLogged += 1
        }
        if !item.note.isEmpty { first.note = [first.note, item.note].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n") }
        first.photo = draft.still
    }

    private static func addMoment(_ uuid: UUID, _ item: SharedItem, _ drafts: [MediaDraft], note: String, for baby: Baby) {
        let p = Persistence.shared
        let m = p.make(Moment.self, for: baby)
        m.uuid = uuid
        m.createdAt = item.createdAt
        m.createdBy = AppState.shared.displayAuthor
        m.baby = baby
        m.date = item.date
        m.note = note.isEmpty ? nil : note
        let single = drafts.count == 1 && drafts[0].kind == .photo
        if !single {
            for (i, d) in drafts.enumerated() {
                let media = p.make(MomentMedia.self, for: baby)
                media.uuid = UUID()
                media.createdAt = item.createdAt
                media.kind = d.kind.rawValue
                media.data = d.data
                media.poster = d.kind == .video ? d.still : nil
                media.duration = d.duration
                media.order = Int16(i)
                media.moment = m
            }
        }
        if let still = drafts.first?.still { m.photo = single ? still : (ImageTools.compressed(still, maxSide: 1000, quality: 0.55) ?? still) }
    }

    /// Opens Memories on what was just shared, when the parent came here for it.
    private static func show(_ item: SharedItem, _ baby: Baby) {
        guard item.createdAt > Date.now.addingTimeInterval(-15 * 60) else { return }
        let state = AppState.shared
        state.selectedBabyURI = uri(baby)
        state.selectedTab = .memories
        state.memoriesPane = item.first == nil ? .moments : .firsts
        guard let kind = item.first else { return }
        let name = item.customTitle ?? FirstsCatalog.kind(id: kind)?.title.text ?? ""
        Celebrations.shared.celebrate(
            "\(baby.displayName): \(name)!",
            subtitle: tr("Saved forever in the Firsts Book, at \(BabyAge.text(birthDate: baby.birth, at: item.date)).",
                         "حُفظت للأبد في كتاب الأوائل، بعمر \(BabyAge.text(birthDate: baby.birth, at: item.date))."),
            icon: FirstsCatalog.kind(id: kind)?.icon ?? .sparkle, delay: 0.6)
    }
}
