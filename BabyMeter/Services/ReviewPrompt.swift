import StoreKit
import SwiftUI
import UIKit

/// Asks for an App Store rating only right after a moment the parent enjoyed
/// (a milestone, a first, a tooth, a saved or shared poster), never on launch or mid-task.
/// Apple shows the system prompt at most three times a year; this keeps us well below that:
/// at least three happy moments, two days after first use, once per app version, 120 days apart.
@MainActor
@Observable
final class ReviewPrompt {
    static let shared = ReviewPrompt()

    /// Bumps when the root view should call `requestReview`.
    private(set) var ask = 0

    private let defaults = UserDefaults.standard
    private let minMoments = 3
    private let minDaysSinceFirstUse = 2.0
    private let minDaysBetweenAsks = 120.0

    private init() {
        if defaults.object(forKey: "review.firstUse") == nil {
            defaults.set(Date.now, forKey: "review.firstUse")
        }
    }

    /// Record a happy moment. `delay` lets a banner or sheet finish first.
    func happyMoment(weight: Int = 1, after delay: Double = 4.6) {
        let count = defaults.integer(forKey: "review.moments") + weight
        defaults.set(count, forKey: "review.moments")
        guard isReady(count) else { return }
        defaults.set(Date.now, forKey: "review.lastAsked")
        defaults.set(appVersion, forKey: "review.lastVersion")
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            ask += 1
        }
    }

    private func isReady(_ count: Int) -> Bool {
        guard count >= minMoments else { return false }
        let firstUse = defaults.object(forKey: "review.firstUse") as? Date ?? .now
        guard Date.now.timeIntervalSince(firstUse) >= minDaysSinceFirstUse * 86_400 else { return false }
        guard defaults.string(forKey: "review.lastVersion") != appVersion else { return false }
        if let last = defaults.object(forKey: "review.lastAsked") as? Date,
           Date.now.timeIntervalSince(last) < minDaysBetweenAsks * 86_400 { return false }
        return true
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }
}

/// Attach once at the root: shows Apple's rating prompt when `ReviewPrompt` asks.
struct ReviewPromptHost: ViewModifier {
    @State private var prompt = ReviewPrompt.shared
    @Environment(\.requestReview) private var requestReview

    func body(content: Content) -> some View {
        content.onChange(of: prompt.ask) { _, _ in requestReview() }
    }
}

extension View {
    func reviewPromptHost() -> some View { modifier(ReviewPromptHost()) }
}

/// The system share sheet, with a callback that says whether the person actually shared.
enum ShareSheet {
    @MainActor
    static func present(_ items: [Any], completed: @escaping @MainActor (Bool) -> Void = { _ in }) {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, done, _, _ in Task { @MainActor in completed(done) } }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let root = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController { top = presented }
        controller.popoverPresentationController?.sourceView = top.view
        controller.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY - 80, width: 1, height: 1)
        top.present(controller, animated: true)
    }
}
