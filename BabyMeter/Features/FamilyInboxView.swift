import SwiftUI
import UserNotifications

/// The bell beside Family & settings. Its badge counts what the family added and this parent hasn't opened yet.
struct InboxBell: View {
    @State private var inbox = FamilyInbox.shared
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: inbox.unread > 0 ? "bell.fill" : "bell")
                .font(.title3)
                .foregroundStyle(inbox.unread > 0 ? Palette.clay : Palette.ink)
                .symbolEffect(.bounce, value: inbox.unread)
                .contentTransition(.symbolEffect(.replace))
                // The toolbar clips to its glass, so the badge stays inside the button's own frame.
                .frame(width: 34, height: 34)
                .overlay(alignment: .topTrailing) {
                    if inbox.unread > 0 {
                        Text(inbox.unread > 9 ? "9+" : "\(inbox.unread)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(Color(light: 0xB8432F, dark: 0xD9553F), in: Capsule())
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .animation(Motion.bouncy, value: inbox.unread)
        }
        .accessibilityLabel(tr("Family updates", "جديد العائلة"))
        .accessibilityValue(inbox.unread > 0 ? tr("\(inbox.unread) new", "\(inbox.unread) جديد") : "")
    }
}

/// Everything the rest of the family added, newest first, each line opening the thing itself.
struct FamilyInboxView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var inbox = FamilyInbox.shared
    @State private var target: SearchTarget?
    @State private var targetBaby: Baby?
    /// Are notifications allowed on this iPhone? nil until known.
    @State private var allowed: Bool?

    private var sections: [(title: String, items: [FamilyUpdate])] {
        let cal = Calendar.current
        var today: [FamilyUpdate] = [], yesterday: [FamilyUpdate] = [], week: [FamilyUpdate] = [], older: [FamilyUpdate] = []
        let weekAgo = Date.now.addingTimeInterval(-7 * 86_400)
        for u in inbox.updates {
            if cal.isDateInToday(u.date) { today.append(u) }
            else if cal.isDateInYesterday(u.date) { yesterday.append(u) }
            else if u.date > weekAgo { week.append(u) }
            else { older.append(u) }
        }
        return [(tr("Today", "اليوم"), today), (tr("Yesterday", "أمس"), yesterday),
                (tr("This week", "هذا الأسبوع"), week), (tr("Earlier", "سابقًا"), older)].filter { !$0.1.isEmpty }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if inbox.updates.isEmpty {
                    empty
                } else {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        if allowed == false { turnOn }
                        ForEach(sections, id: \.title) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(section.title)
                                    .font(.serif(.title3))
                                    .foregroundStyle(Palette.ink)
                                    .padding(.horizontal, 4)
                                VStack(spacing: 0) {
                                    ForEach(section.items) { update in
                                        Button { open(update) } label: {
                                            InboxRow(update: update, fresh: inbox.unreadIDs.contains(update.id), showsBaby: inbox.severalBabies)
                                        }
                                        .buttonStyle(InboxRowStyle())
                                        if update.id != section.items.last?.id {
                                            Divider().overlay(Palette.hairline).padding(.leading, 82)
                                        }
                                    }
                                }
                                .background(Palette.surface.opacity(0.9))
                                .clipShape(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
                            }
                        }
                    }
                    .padding(Metrics.pad)
                    .padding(.bottom, 24)
                    .readableWidth()
                }
            }
            .screenBackground()
            .navigationTitle(tr("Family updates", "جديد العائلة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Mark all seen", "شوهد الكل")) {
                        Haptics.success()
                        withAnimation(Motion.fluid) { inbox.markAllSeen() }
                    }
                    .disabled(inbox.unread == 0)
                }
                ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } }
            }
            .searchDestinations($target, baby: targetBaby ?? baby)
        }
        .task {
            allowed = await Reminders.isAuthorized()
            await openPending()
        }
        .onChange(of: state.inboxOpen) { _, id in if id != nil { Task { await openPending() } } }
        .onChange(of: phase) { _, new in
            if new == .active { Task { allowed = await Reminders.isAuthorized() } }
        }
    }

    private var empty: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle().fill(Palette.claySoft).frame(width: 112, height: 112)
                Image(systemName: "bell").font(.system(size: 42, weight: .light)).foregroundStyle(Palette.clay)
            }
            .padding(.top, 70)
            Text(tr("Nothing new yet", "لا جديد بعد"))
                .font(.serif(.title2))
                .foregroundStyle(Palette.ink)
            Text(tr("When someone in \(baby.displayName)'s family adds a photo, a first, a temperature or anything else, it shows up here.",
                    "عندما يضيف أحد من عائلة \(baby.displayName) صورة أو أول مرة أو قياس حرارة أو أي شيء آخر، يظهر هنا."))
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
            Button(tr("Invite family", "ادعُ العائلة")) {
                dismiss()
                Task { try? await Task.sleep(for: .milliseconds(450)); state.showSettings = true }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 8)
        }
        .padding(.horizontal, 36)
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity)
    }

    /// The update whose notification was just tapped.
    private func openPending() async {
        guard let id = state.inboxOpen, let update = inbox.update(id: id) else { return }
        state.inboxOpen = nil
        try? await Task.sleep(for: .milliseconds(450))   // let this page finish rising
        open(update)
    }

    private var turnOn: some View {
        HStack(spacing: 14) {
            Image(systemName: "bell.badge.fill").font(.title2).foregroundStyle(Palette.clay)
            Text(tr("Get these on your iPhone the moment they're added.", "لتصلك على شاشة الآيفون فور إضافتها."))
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
            Spacer(minLength: 4)
            Button(tr("Turn on", "تفعيل")) {
                Task {
                    if await Reminders.requestPermission() {
                        withAnimation(Motion.fluid) { allowed = true }
                    } else if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        // Declined before: iOS only lets the parent change it in Settings.
                        await UIApplication.shared.open(url)
                    }
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.clay)
        }
        .card(padding: 16)
    }

    private func open(_ update: FamilyUpdate) {
        Haptics.tap()
        inbox.markSeen(update)
        if let url = URL(string: update.baby), let context = baby.managedObjectContext,
           let id = context.persistentStoreCoordinator?.managedObjectID(forURIRepresentation: url),
           let its = try? context.existingObject(with: id) as? Baby {
            targetBaby = its
            var stays = false
            if case .open = update.destination { stays = true }
            if its != baby, !stays { state.selectedBabyURI = update.baby }
        }
        switch update.destination {
        case .open(let t): target = t
        case .visit: leave { state.showDoctorVisit = true }
        case .growth: leave { state.selectedTab = .grow }
        case .today: leave { state.selectedTab = .today }
        case .foods: leave { state.showFoods = true }
        }
    }

    private func leave(_ then: @escaping @MainActor () -> Void) {
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            then()
        }
    }
}

private struct InboxRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(configuration.isPressed ? Palette.sunken : .clear)
    }
}

private struct InboxRow: View {
    let update: FamilyUpdate
    let fresh: Bool
    let showsBaby: Bool

    private var who: String {
        let name = update.author.map(FamilyNames.shown) ?? tr("Family", "العائلة")
        return showsBaby ? "\(name) · \(update.babyName)" : name
    }

    var body: some View {
        HStack(spacing: 14) {
            picture
            VStack(alignment: .leading, spacing: 3) {
                Text(who)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(update.kind.tint)
                Text(update.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
                if !update.detail.isEmpty {
                    Text(update.detail)
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                        .lineLimit(2)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 8) {
                Text(RelativeText.short(update.date)).font(.caption2).foregroundStyle(Palette.inkFaint)
                Circle().fill(Palette.clay).frame(width: 8, height: 8).opacity(fresh ? 1 : 0)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .background(fresh ? Palette.claySoft.opacity(0.45) : .clear)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var picture: some View {
        ZStack {
            if update.photo != nil {
                StoredPhoto(data: update.photo, key: update.photoKey, maxSide: 180) { update.kind.soft }
                    .frame(width: 54, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: update.kind.symbol)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Palette.onAccent)
                            .frame(width: 21, height: 21)
                            .background(update.kind.tint, in: Circle())
                            .overlay(Circle().strokeBorder(Palette.surface, lineWidth: 2))
                            .offset(x: 5, y: 5)
                    }
            } else {
                Image(systemName: update.kind.symbol)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(update.kind.tint)
                    .frame(width: 54, height: 54)
                    .background(update.kind.soft, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
        }
        .frame(width: 58)
        .accessibilityHidden(true)
    }
}

/// "5 min ago" in the app's language, not the phone's.
@MainActor
enum RelativeText {
    private static var formatters: [String: RelativeDateTimeFormatter] = [:]

    static func short(_ date: Date) -> String {
        if Date.now.timeIntervalSince(date) < 60 { return tr("now", "الآن") }
        if Date.now.timeIntervalSince(date) > 6 * 86_400 { return date.shortText }
        let f = formatters[L10n.code] ?? {
            let f = RelativeDateTimeFormatter()
            f.locale = L10n.locale
            f.unitsStyle = .short
            formatters[L10n.code] = f
            return f
        }()
        return f.localizedString(for: date, relativeTo: .now)
    }
}

/// Used only by the screenshot workflow: posts the sample family's updates for real, and writes down what iOS shows.
struct NoticeCheckView: View {
    @ObservedObject var baby: Baby
    @State private var log = "…"

    var body: some View { Text(log).font(.caption).padding().task { await run() } }

    @MainActor
    private func run() async {
        let center = UNUserNotificationCenter.current()
        // Provisional permission needs no tap in the Simulator.
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge, .provisional])) ?? false
        let defaults = UserDefaults.standard
        defaults.set(Date.now.addingTimeInterval(-20 * 3600), forKey: "inbox.since." + (baby.uuid?.uuidString ?? ""))
        defaults.removeObject(forKey: "inbox.noticed")
        defaults.removeObject(forKey: "inbox.seen")
        let inbox = FamilyInbox.shared
        var text = "granted \(granted)\n"
        func note(_ name: String) async {
            try? await Task.sleep(for: .seconds(4))
            let shown = await center.deliveredNotifications()
            text += "\n== \(name): unread \(inbox.unread), on the iPhone \(shown.count)\n"
            for n in shown {
                let c = n.request.content
                text += "- \(c.title) | \(c.subtitle) | \(c.body.replacingOccurrences(of: "\n", with: " / ")) | photo \(c.attachments.count) | badge \(c.badge ?? 0) | \(c.interruptionLevel.rawValue)\n"
            }
            log = text
        }
        inbox.refresh()
        await note("after the family's additions")
        inbox.refresh()
        await note("refreshed again, nothing new")
        if let first = inbox.updates.first { inbox.markSeen(first) }
        await note("opened one")
        if ScreenshotMode.filmStyle != "keep" {
            inbox.markAllSeen()
            await note("mark all seen")
        }
        if let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            try? text.write(to: folder.appendingPathComponent("notices.txt"), atomically: true, encoding: .utf8)
        }
    }
}
