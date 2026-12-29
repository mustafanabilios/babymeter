import Combine
import CoreData
import SwiftUI
import XCTest
@testable import BabyMeterBabyGrowthAndMilestoneTracker

/// What iCloud brings in is saved by a background context, not by the screens. A moment added or deleted on the other
/// parent's phone must show up here without touching anything.
@MainActor
final class FamilyMergeTests: XCTestCase {
    private struct ListView: View {
        @ObservedObject var baby: Baby
        let drawn: ([String]) -> Void
        var body: some View {
            let notes = baby.momentList.compactMap(\.note).sorted()
            let _ = drawn(notes)
            Text(notes.joined())
        }
    }

    private func makeBaby(_ p: Persistence) -> Baby {
        let baby = p.newBaby()
        baby.name = "Merge"
        for n in ["a", "b"] {
            let m = p.make(Moment.self, for: baby)
            m.uuid = UUID(); m.note = n; m.date = .now; m.baby = baby
        }
        p.save()
        return baby
    }

    /// Adds "c" and deletes "a" in one go, the way an import does: the count stays the same.
    private func arrive(_ p: Persistence, _ id: NSManagedObjectID) async throws {
        let context = p.container.newBackgroundContext()
        context.transactionAuthor = "NSCloudKitMirroringDelegate.import"
        try await context.perform {
            let baby = try context.existingObject(with: id) as! Baby
            let m = NSEntityDescription.insertNewObject(forEntityName: "Moment", into: context) as! Moment
            if let store = id.persistentStore { context.assign(m, to: store) }
            m.uuid = UUID(); m.note = "c"; m.date = .now; m.baby = baby
            for old in (baby.moments as? Set<Moment>) ?? [] where old.note == "a" { context.delete(old) }
            try context.save()
        }
    }

    private func show(_ baby: Baby, _ drawn: @escaping ([String]) -> Void) throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: ListView(baby: baby, drawn: drawn))
        window.isHidden = false
        return window
    }

    func testAddAndDeleteOnAnotherPhoneRedrawTheList() async throws {
        let p = Persistence.shared
        let baby = makeBaby(p)
        defer { p.delete(baby) }
        var last: [String] = []
        let window = try show(baby) { last = $0 }
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(last, ["a", "b"])
        try await arrive(p, baby.objectID)
        try await Task.sleep(for: .seconds(2))
        print("MERGE now draws:", last)
        XCTAssertEqual(last, ["b", "c"])
        window.isHidden = true
    }

    /// Not a requirement, a measurement: what Core Data does by itself, without the app's own nudge.
    func testWhatCoreDataDoesAlone() async throws {
        let p = Persistence(localOnly: true)
        let baby = makeBaby(p)
        var sent = 0
        let watch = baby.objectWillChange.sink { sent += 1 }
        try await arrive(p, baby.objectID)
        try await Task.sleep(for: .seconds(2))
        print("MERGE alone: change signals", sent, "list", ((baby.moments as? Set<Moment>) ?? []).compactMap(\.note).sorted())
        watch.cancel()
    }

    func testPrivateSuccessDoesNotHideFamilyFailure() {
        let status = SyncStatus()
        status.note("send", "family", .now, "blocked")
        status.note("receive", "mine", .now, nil)
        status.note("send", "mine", .now, nil)
        XCTAssertEqual(status.sendingProblem("family"), "blocked")
        XCTAssertNil(status.problem("mine"))
        status.note("send", "family", .now, nil)
        XCTAssertNil(status.problem("family"))
    }
}

/// Two parents who use the same name on both phones still hear about each other's additions.
@MainActor
final class FamilyNoticeTests: XCTestCase {
    func testSameNameFromAnotherAccountIsNews() throws {
        let p = Persistence.shared
        let baby = p.newBaby()
        baby.name = "Notice"
        let m = p.make(Moment.self, for: baby)
        m.uuid = UUID(); m.date = .now; m.baby = baby
        m.createdAt = .now.addingTimeInterval(5); m.createdBy = "Mustafa"
        FamilyActivity.myAuthor = "Mustafa"
        p.save()
        defer { p.delete(baby) }
        let id = "moment-" + m.uuid!.uuidString
        FamilyInbox.shared.refresh()
        XCTAssertNil(FamilyInbox.shared.update(id: id), "My own addition is not news")
        FamilyArrivals.addForeign([m])
        FamilyInbox.shared.refresh()
        XCTAssertNotNil(FamilyInbox.shared.update(id: id))
        XCTAssertTrue(FamilyInbox.shared.unreadIDs.contains(id))
    }
}
