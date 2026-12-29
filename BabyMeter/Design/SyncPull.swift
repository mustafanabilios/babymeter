import CoreData
import SwiftUI
import UIKit

// MARK: - Sync now

/// Asks iCloud for the family's latest changes and waits until they are in, so a parent can pull
/// Memories down and see what the other parent just added.
///
/// NSPersistentCloudKitContainer has no public "sync now". It imports when CloudKit pushes and when the
/// app becomes active, so this saves anything pending (an export), tells the container the app just
/// became active (an import), and waits for that import to finish.
@MainActor
enum FamilyRefresh {
    enum Outcome: Equatable { case synced, nothingNew, failed(String) }

    static func run(timeout: Duration = .seconds(15)) async -> Outcome {
        let container = Persistence.shared.container
        let context = container.viewContext
        if context.hasChanges { try? context.save() }

        let kickoff = Date()
        // Each store syncs on its own: the parent's own data can finish long before the family's.
        let needed = Persistence.shared.storesInUse()
        var done = Set<String>()
        var problem: String?
        let waiter = Task { @MainActor in
            let events = NotificationCenter.default.notifications(
                named: NSPersistentCloudKitContainer.eventChangedNotification, object: container)
            for await note in events {
                guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                        as? NSPersistentCloudKitContainer.Event,
                      event.type == .import, let end = event.endDate, end >= kickoff,
                      needed.isEmpty || needed.contains(event.storeIdentifier) else { continue }
                if let error = event.error { problem = SyncStatus.describe(error) }
                done.insert(event.storeIdentifier)
                if done.isSuperset(of: needed) { return }
            }
        }
        // Let the waiter start listening before the import can begin.
        try? await Task.sleep(for: .milliseconds(80))
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: UIApplication.shared)

        let deadline = Task { try? await Task.sleep(for: timeout); waiter.cancel() }
        await waiter.value
        deadline.cancel()
        // Read what is in the store now, not the snapshot the screens were on.
        try? context.setQueryGenerationFrom(.current)
        context.refreshAllObjects()
        if let problem { return .failed(problem) }
        return !done.isEmpty && done.isSuperset(of: needed) ? .synced : .nothingNew
    }
}

// MARK: - The mark as a sync indicator

/// The app's mark, small: the dawn disc, the sleeping baby and the meter ring.
/// Pulling fills the ring; while syncing it fills and empties; when done it closes and the baby gives a little nod.
struct SyncMark: View {
    enum Phase: Equatable { case pulling(CGFloat), syncing, done, failed }

    let phase: Phase
    var size: CGFloat = 48

    @State private var nod = false

    var body: some View {
        let frame = size * 1.24
        let k = frame / 1024
        ZStack {
            Circle()
                .fill(LinearGradient(stops: [.init(color: Self.color(0xF7B391), location: 0),
                                             .init(color: Self.color(0xEBA3B1), location: 0.52),
                                             .init(color: Self.color(0xA897DD), location: 1)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: size, height: size)
                .shadow(color: Self.color(0xA897DD).opacity(0.3), radius: 6, y: 3)

            TimelineView(.animation(paused: phase != .syncing)) { context in
                let span = arc(at: context.date)
                ZStack {
                    LogoArc(from: span.from, to: span.to)
                        .stroke(Self.cream, style: StrokeStyle(lineWidth: 64 * k, lineCap: .round))
                    MeterDot(progress: span.to, radius: 52)
                        .fill(Self.color(0xF7D27F))
                        .opacity(span.to - span.from > 0.02 ? 1 : 0)
                }
            }
            .frame(width: frame, height: frame)
            .opacity(phase == .failed ? 0.5 : 1)

            ZStack {
                FaceShape(shade: true).fill(Self.color(0xF6E4D8))
                FaceShape(shade: false).fill(Self.cream)
                FeatureShape(feature: .eyes)
                    .stroke(Self.ink, style: StrokeStyle(lineWidth: 22 * k, lineCap: .round))
                FeatureShape(feature: .smile)
                    .stroke(Self.ink, style: StrokeStyle(lineWidth: 18 * k, lineCap: .round))
                FeatureShape(feature: .cheeks).fill(Self.color(0xF4A189))
            }
            .frame(width: frame, height: frame)
            .scaleEffect(nod ? 1.14 : 1, anchor: UnitPoint(x: 0.5, y: 534.0 / 1024))
        }
        .frame(width: frame, height: frame)
        .onChange(of: phase) { _, new in
            guard new == .done else { return }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.45)) { nod = true }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.6).delay(0.2)) { nod = false }
        }
        .accessibilityHidden(true)
    }

    /// Which part of the ring is drawn.
    private func arc(at date: Date) -> (from: CGFloat, to: CGFloat) {
        switch phase {
        case .pulling(let p): return (0, max(0, min(p, 1)))
        case .done, .failed: return (0, 1)
        case .syncing:
            let period = 1.5
            let t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            let ease = { (x: Double) -> CGFloat in CGFloat(x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2) }
            return t < 0.5 ? (0, ease(t / 0.5)) : (ease((t - 0.5) / 0.5), 1)
        }
    }

    private static let cream = color(0xFFF8F0)
    private static let ink = color(0x2B3556)
    private static func color(_ hex: UInt32) -> Color { Color(UIColor(hex: hex)) }
}

/// A slice of the meter ring, `from` and `to` measured along it (0 at the upper left, 1 at the upper right).
struct LogoArc: Shape {
    var from: CGFloat
    var to: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let a = max(0, min(from, 1)), b = max(0, min(to, 1))
        guard b - a > 0.001 else { return path }
        let steps = max(8, Int(120 * (b - a)))
        path.move(to: MeterArc.point(a, in: rect))
        for i in 1...steps { path.addLine(to: MeterArc.point(a + (b - a) * CGFloat(i) / CGFloat(steps), in: rect)) }
        return path
    }
}
