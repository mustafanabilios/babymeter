import Foundation
import UserNotifications
import WidgetKit
import AuthenticationServices
import UIKit

// MARK: - Gentle notifications

/// A few warm, useful notes — never nagging. Month birthdays, the weekly letter in the
/// first three months, and an honest reminder before a free trial ends.
enum Reminders {
    static let prefix = "bm."

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func isAuthorized() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    @MainActor
    static func reschedule(for baby: Baby?, enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(prefix + "baby.") }
        center.removePendingNotificationRequests(withIdentifiers: ours)
        guard enabled, let baby, await isAuthorized() else { return }

        let name = baby.displayName
        let birth = Calendar.current.startOfDay(for: baby.birth)
        let now = Date.now
        var requests: [UNNotificationRequest] = []

        // Weekly letters for the first 12 weeks.
        for week in 1...12 {
            guard let date = Calendar.current.date(byAdding: .day, value: week * 7, to: birth), date > now else { continue }
            let age = BabyAge(birthDate: baby.birth, gestationalWeeks: baby.weeksAtBirth, now: date)
            let entry = WeeklyGuide.entry(for: age)
            let content = UNMutableNotificationContent()
            content.title = tr("\(name) is \(week) weeks old", "عمر \(name) اليوم \(Count.weeks(week))")
            content.body = tr("This week: \(entry.title.en). See what's new.", "هذا الأسبوع: \(entry.title.ar). اكتشف الجديد.")
            content.sound = .default
            requests.append(request("week\(week)", content, at: date))
        }

        // Month birthdays for the next 6 months.
        let months = baby.age.months
        for m in (months + 1)...(months + 6) {
            guard let date = Calendar.current.date(byAdding: .month, value: m, to: birth), date > now else { continue }
            let content = UNMutableNotificationContent()
            content.title = m % 12 == 0
                ? tr("Happy birthday, \(name)! 🎂", "عيد ميلاد سعيد يا \(name)! 🎂")
                : tr("\(name) is \(m) months old today", "عمر \(name) اليوم \(Count.months(m))")
            content.body = tr("Take this month's photo and make the month card.", "التقط صورة هذا الشهر واصنع بطاقة الشهر.")
            content.sound = .default
            requests.append(request("month\(m)", content, at: date))
        }

        // Check-ups: three days before each of the next two, a nudge to write down questions.
        var visits = 0
        for v in WellVisit.all where visits < 2 {
            guard let visitDate = Calendar.current.date(byAdding: .day, value: v.day, to: birth),
                  let date = Calendar.current.date(byAdding: .day, value: -3, to: visitDate), date > now else { continue }
            visits += 1
            let content = UNMutableNotificationContent()
            content.title = tr("\(v.title.en) coming up", "\(v.title.ar) قريبًا")
            content.body = tr("Anything you want to ask about \(name)? Add it to your questions for the doctor.",
                              "عندك سؤال عن \(name)؟ أضفه إلى أسئلتك للطبيب.")
            content.sound = .default
            requests.append(request("visit-\(v.id)", content, at: date))
        }

        for r in requests.prefix(40) { try? await center.add(r) }
    }

    private static func request(_ id: String, _ content: UNNotificationContent, at day: Date) -> UNNotificationRequest {
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: day)
        parts.hour = 9
        parts.minute = 30
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: prefix + "baby." + id, content: content, trigger: trigger)
    }

    /// Two days before a free trial converts — the honest thing to do, and it builds trust.
    static func scheduleTrialReminder(trialEnds: Date) async {
        guard await isAuthorized() else { return }
        guard let fire = Calendar.current.date(byAdding: .day, value: -2, to: trialEnds), fire > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = tr("Your BabyMeter Plus trial ends in 2 days", "تنتهي تجربتك المجانية لبيبي ميتر بلس بعد يومين")
        content.body = tr("Nothing to do if you'd like to keep it. You can cancel anytime in Settings.", "لا شيء عليك فعله إن أردت الاستمرار. يمكنك الإلغاء في أي وقت من الإعدادات.")
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, fire.timeIntervalSinceNow), repeats: false)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: prefix + "trial", content: content, trigger: trigger))
    }
}

// MARK: - Widget bridge

/// Writes the active baby's snapshot and a few downscaled photos into the App Group.
enum WidgetBridge {
    @MainActor
    static func update(baby: Baby?, isPremium: Bool) {
        guard let baby, let folder = WidgetSnapshot.photoFolderURL else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        if let old = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for url in old { try? fm.removeItem(at: url) }
        }

        var photos: [Data] = []
        if let p = baby.photo { photos.append(p) }
        if isPremium {
            photos.append(contentsOf: baby.allPhotos.prefix(5).map(\.data))
        }

        var names: [String] = []
        for (i, data) in photos.enumerated() {
            guard let jpeg = ImageTools.jpeg(data, maxSide: 700, quality: 0.8) else { continue }
            let name = "photo-\(i)-\(UUID().uuidString.prefix(6)).jpg"
            if (try? jpeg.write(to: folder.appendingPathComponent(name), options: .atomic)) != nil {
                names.append(name)
            }
        }

        let saved = Set(baby.firstList.compactMap(\.kind))
        let next = FirstsCatalog.nextPrompt(ageMonths: baby.age.developmentalMonths, saved: saved)
        let snapshot = WidgetSnapshot(
            babyName: baby.displayName,
            birthDate: baby.birth,
            gestationalWeeks: baby.weeksAtBirth,
            isGirl: baby.isGirl,
            language: L10n.code,
            headline: WeeklyGuide.entry(for: baby.age).title.text,
            nextFirst: next?.title.text,
            firstsCount: baby.firstList.count,
            photoFiles: names,
            isPremium: isPremium,
            updatedAt: .now
        )
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Sign in with Apple

enum Account {
    /// Stores the Apple user ID and the name Apple shares the first time.
    @MainActor
    static func handle(_ result: Result<ASAuthorization, Error>, state: AppState) -> Bool {
        guard case .success(let auth) = result,
              let credential = auth.credential as? ASAuthorizationAppleIDCredential else { return false }
        state.appleUserID = credential.user
        if let given = credential.fullName?.givenName, !given.isEmpty, state.parentName.isEmpty {
            state.parentName = given
        }
        return true
    }

    /// Signs out locally if the person revoked BabyMeter in their Apple ID settings.
    @MainActor
    static func verify(state: AppState) async {
        guard let id = state.appleUserID else { return }
        let status = await withCheckedContinuation { (continuation: CheckedContinuation<ASAuthorizationAppleIDProvider.CredentialState, Never>) in
            ASAuthorizationAppleIDProvider().getCredentialState(forUserID: id) { state, _ in
                continuation.resume(returning: state)
            }
        }
        if status == .revoked || status == .notFound { state.appleUserID = nil }
    }
}
