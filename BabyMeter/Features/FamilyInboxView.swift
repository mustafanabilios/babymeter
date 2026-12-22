import SwiftUI

/// The bell beside Family & settings. Its badge counts what the family added since it was last opened.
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
    @State private var inbox = FamilyInbox.shared
    /// What was new when the page opened: stays marked while it is being read.
    @State private var fresh: Set<String> = []
    @State private var target: SearchTarget?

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
                        ForEach(sections, id: \.title) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(section.title)
                                    .font(.serif(.title3))
                                    .foregroundStyle(Palette.ink)
                                    .padding(.horizontal, 4)
                                VStack(spacing: 0) {
                                    ForEach(section.items) { update in
                                        Button { open(update) } label: {
                                            InboxRow(update: update, fresh: fresh.contains(update.id))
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
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } } }
            .searchDestinations($target, baby: baby)
        }
        .onAppear {
            fresh = inbox.unreadIDs
            inbox.markAllSeen()
        }
        .onChange(of: inbox.updates) { _, _ in
            // Something arrived while the page is open.
            fresh.formUnion(inbox.unreadIDs)
            inbox.markAllSeen()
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

    private func open(_ update: FamilyUpdate) {
        Haptics.tap()
        switch update.destination {
        case .open(let t): target = t
        case .visit: leave { state.showDoctorVisit = true }
        case .growth: leave { state.selectedTab = .grow }
        case .today: leave { state.selectedTab = .today }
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

    var body: some View {
        HStack(spacing: 14) {
            picture
            VStack(alignment: .leading, spacing: 3) {
                Text(update.author ?? tr("Family", "العائلة"))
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
