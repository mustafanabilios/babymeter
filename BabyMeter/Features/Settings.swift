import SwiftUI
import CloudKit
import StoreKit
import AuthenticationServices

/// Family & Settings: who you are, who you share with, and how BabyMeter behaves.
struct SettingsView: View {
    @ObservedObject var baby: Baby
    let babies: [Baby]

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var iCloudAvailable: Bool?
    @State private var share: CKShare?
    @State private var isPreparingShare = false
    @State private var shareError: String?
    @State private var editingBaby: ObjectSheet<Baby>?
    @State private var addingBaby = false
    @State private var confirmDelete = false
    @State private var confirmDeleteAccount = false
    @State private var showOfferCode = false
    /// True from opening the code sheet until Plus turns on, so we can say the code worked.
    @State private var awaitingCode = false
    @State private var plusNotice: String?
    @State private var confirmStopSharing = false
    @State private var notificationsOn: Bool?
    @State private var checking = false
    @State private var report: FamilyCheckup.Report?

    private let persistence = Persistence.shared

    var body: some View {
        @Bindable var state = state
        NavigationStack {
            Form {
                Group {
                    accountSection
                    familySection
                    babiesSection
                    Section(tr("Preferences", "التفضيلات")) {
                        Picker(tr("Language", "اللغة"), selection: $state.language) {
                            ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                        }
                        Picker(tr("Units", "الوحدات"), selection: $state.units) {
                            ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
                        }
                        Toggle(tr("Weekly notes & month birthdays", "رسائل أسبوعية وتذكير بالأشهر"), isOn: $state.remindersOn)
                            .onChange(of: state.remindersOn) { _, on in
                                Task {
                                    if on { state.remindersOn = await Reminders.requestPermission() }
                                    await Reminders.reschedule(for: baby, enabled: state.remindersOn)
                                }
                            }
                    }
                    widgetSection
                    plusSection
                    aboutSection
                    if !persistence.isParticipant(baby) {
                        Section {
                            Button(tr("Delete \(baby.displayName)'s data", "حذف بيانات \(baby.displayName)"), role: .destructive) { confirmDelete = true }
                        } footer: {
                            Text(tr("Removes this baby and all their memories from every device and from anyone you share with.", "يحذف هذا الطفل وكل ذكرياته من كل الأجهزة ومن كل من تشاركه معهم."))
                        }
                    }
                }
                .listRowBackground(Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(PaperBackground())
            .navigationTitle(tr("Family & settings", "العائلة والإعدادات"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } }
            }
            .task {
                await refreshShare()
                notificationsOn = await Reminders.isAuthorized()
                let status = try? await persistence.ckContainer.accountStatus()
                iCloudAvailable = status == .available
            }
            .confirmationDialog(tr("Stop sharing \(baby.displayName)?", "إيقاف مشاركة \(baby.displayName)؟"), isPresented: $confirmStopSharing, titleVisibility: .visible) {
                Button(tr("Stop sharing", "إيقاف المشاركة"), role: .destructive) {
                    Task {
                        do { try await persistence.stopSharing(baby); share = nil }
                        catch { shareError = SyncStatus.describe(error) }
                    }
                }
            } message: {
                Text(tr("You keep every memory. Your partner loses access.", "تحتفظ بكل الذكريات، ويفقد شريكك الوصول."))
            }
            .paywallHost()
            .sheet(item: $editingBaby) { item in BabyProfileEditor(baby: item.object) }
            .sheet(isPresented: $addingBaby) { BabyProfileEditor(baby: nil) }
            .offerCodeRedemption(isPresented: $showOfferCode) { _ in
                Task { await store.codeSheetClosed(); announceCode() }
            }
            .onChange(of: store.isPremium) { _, _ in announceCode() }
            .onChange(of: showOfferCode) { _, _ in announceCode() }
            // Buying from the paywall isn't a code working.
            .onChange(of: state.paywallReason) { _, reason in if reason != nil { awaitingCode = false } }
            .alert(tr("BabyMeter Plus", "بيبي ميتر بلس"),
                   isPresented: Binding(get: { plusNotice != nil }, set: { if !$0 { plusNotice = nil } })) {
                Button(tr("OK", "حسنًا"), role: .cancel) {}
            } message: {
                Text(plusNotice ?? "")
            }
            .confirmationDialog(tr("Delete your BabyMeter account?", "حذف حسابك في بيبي ميتر؟"), isPresented: $confirmDeleteAccount, titleVisibility: .visible) {
                Button(tr("Delete account and all data", "حذف الحساب وكل البيانات"), role: .destructive) { deleteAccount() }
                Button(tr("Delete account, keep my baby's data", "حذف الحساب مع الاحتفاظ ببيانات طفلي")) { state.appleUserID = nil; state.parentName = "" }
            } message: {
                Text(tr("Your account is your Sign in with Apple link and your name, kept only on this iPhone. BabyMeter has no server copy. Deleting all data also removes every baby, memory and photo from this iPhone and your iCloud. To also remove BabyMeter from your Apple ID, open Settings → your name → Sign in with Apple.",
                        "حسابك هو ربط تسجيل الدخول عبر Apple واسمك، ويُحفظان على هذا الجهاز فقط. لا يحتفظ بيبي ميتر بأي نسخة على خوادمه. حذف كل البيانات يزيل أيضًا كل الأطفال والذكريات والصور من هذا الجهاز ومن iCloud الخاص بك. لإزالة بيبي ميتر من حساب Apple افتح الإعدادات ← اسمك ← تسجيل الدخول عبر Apple."))
            }
            .confirmationDialog(tr("Delete \(baby.displayName)?", "حذف \(baby.displayName)؟"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(tr("Delete forever", "حذف نهائي"), role: .destructive) {
                    let remaining = babies.filter { $0 != baby }
                    state.selectedBabyURI = remaining.first?.objectID.uriRepresentation().absoluteString ?? ""
                    persistence.delete(baby)
                    if remaining.isEmpty { state.hasOnboarded = false }
                    dismiss()
                }
            } message: {
                Text(tr("This can't be undone.", "لا يمكن التراجع عن هذا."))
            }
        }
    }

    /// Deletes the account (the local Sign in with Apple link and name) and every baby with all their data.
    private func deleteAccount() {
        for b in babies { persistence.delete(b) }
        SpotlightIndex.clear()
        state.appleUserID = nil
        state.parentName = ""
        state.selectedBabyURI = ""
        state.hasOnboarded = false
        dismiss()
    }

    // MARK: Account

    private var accountSection: some View {
        Section {
            HStack(spacing: 14) {
                IconBlob(icon: state.role == .dad ? .wave : .social, tint: Palette.clay, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.parentName.isEmpty ? state.role.title : state.parentName).font(.headline)
                    Text(state.appleUserID != nil ? tr("Signed in with Apple", "مسجّل عبر Apple") : tr("Not signed in", "غير مسجّل"))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            if state.appleUserID == nil {
                SignInWithAppleButton(.signIn) { request in
                    request.requestedScopes = [.fullName]
                } onCompletion: { result in
                    _ = Account.handle(result, state: state)
                }
                .frame(height: 48)
                .clipShape(Capsule())
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } else {
                Button(tr("Sign out", "تسجيل الخروج")) { state.appleUserID = nil }
                Button(tr("Delete account", "حذف الحساب"), role: .destructive) { confirmDeleteAccount = true }
            }
            HStack {
                Label(tr("iCloud sync", "مزامنة iCloud"), systemImage: "icloud")
                Spacer()
                switch iCloudAvailable {
                case .some(true): Text(tr("On", "مفعّلة")).foregroundStyle(Palette.sage)
                case .some(false): Text(tr("Sign in to iCloud in Settings", "سجّل الدخول إلى iCloud من الإعدادات")).font(.footnote).foregroundStyle(Palette.butter)
                case .none: ProgressView()
                }
            }
        } header: {
            Text(tr("You", "أنت"))
        }
    }

    // MARK: Family sharing

    private var familySection: some View {
        Section {
            otherBabyNote
            if persistence.isParticipant(baby) {
                participantRows
            } else if let share, share.publicPermission != .none || share.participants.count > 1 {
                ownerSharedRows(share)
            } else {
                inviteRow
            }
            if let shareError {
                Text(shareError).font(.footnote).foregroundStyle(Palette.alert)
            }
            syncRow
        } header: {
            Text(tr("Family", "العائلة"))
        } footer: {
            Text(tr("Send the link by WhatsApp, Messages or email. Whoever opens it joins \(baby.displayName)'s timeline with their own iCloud: you both see and add the same moments, firsts and milestones, and each of you gets a notification when the other adds something.",
                    "أرسل الرابط عبر واتساب أو الرسائل أو البريد. من يفتحه ينضم إلى يوميات \(baby.displayName) بحساب iCloud الخاص به: تريان وتضيفان نفس اللحظات والأوائل والمهارات، ويصل لكل منكما إشعار عندما يضيف الآخر شيئًا."))
        }
    }

    private var inviteRow: some View {
        Button {
            state.requirePlus(.sharing, isPremium: store.isPremium) { Task { await invite() } }
        } label: {
            HStack(spacing: 14) {
                IconBlob(icon: .social, tint: Palette.clay, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Invite your partner", "ادعُ شريكك")).font(.headline).foregroundStyle(Palette.ink)
                    Text(tr("One link. They join in a tap.", "رابط واحد، وينضم بلمسة.")).font(.footnote).foregroundStyle(Palette.inkSoft)
                }
                Spacer()
                if isPreparingShare { ProgressView() } else if !store.isPremium { PlusBadge() }
            }
        }
        .disabled(isPreparingShare || iCloudAvailable == false)
    }

    @ViewBuilder
    private func ownerSharedRows(_ share: CKShare) -> some View {
        let others = share.participants.filter { $0.role != .owner && $0.acceptanceStatus != .removed }
        if others.isEmpty {
            HStack(spacing: 12) {
                Image(systemName: "hourglass").foregroundStyle(Palette.butter)
                Text(tr("Waiting for your partner to open the link", "بانتظار أن يفتح شريكك الرابط"))
                    .font(.subheadline).foregroundStyle(Palette.inkSoft)
            }
        }
        ForEach(others, id: \.self) { participant in
            HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.fill").font(.title2).foregroundStyle(Palette.clay)
                Text(participantName(participant))
                Spacer()
                Text(participant.acceptanceStatus == .accepted ? tr("Joined", "انضم") : tr("Invited", "تمت الدعوة"))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(participant.acceptanceStatus == .accepted ? Palette.sage : Palette.inkSoft)
            }
        }
        Button {
            Task { await invite() }
        } label: {
            HStack {
                Label(tr("Send the invite link", "أرسل رابط الدعوة"), systemImage: "link")
                Spacer()
                if isPreparingShare { ProgressView() }
            }
        }
        .disabled(isPreparingShare)
        notificationsRow
        Button(tr("Stop sharing", "إيقاف المشاركة"), role: .destructive) { confirmStopSharing = true }
    }

    @ViewBuilder
    private var participantRows: some View {
        HStack(spacing: 14) {
            IconBlob(icon: .social, tint: Palette.sage, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("You're part of \(baby.displayName)'s family", "أنت من عائلة \(baby.displayName)")).font(.headline)
                Text(tr("Everything you add is shared instantly.", "كل ما تضيفه يُشارك فورًا.")).font(.footnote).foregroundStyle(Palette.inkSoft)
            }
        }
        notificationsRow
        Button(tr("Leave this family", "مغادرة هذه العائلة"), role: .destructive) {
            Task { await openManage() }
        }
    }

    private var notificationsRow: some View {
        HStack {
            Label(tr("Family updates", "تنبيهات العائلة"), systemImage: "bell.badge")
            Spacer()
            if notificationsOn == true {
                Text(tr("On", "مفعّلة")).foregroundStyle(Palette.sage)
            } else {
                Button(tr("Turn on", "تفعيل")) {
                    Task { notificationsOn = await Reminders.requestPermission() }
                }
                .font(.subheadline.weight(.semibold))
            }
        }
    }

    @ViewBuilder
    private var syncRow: some View {
        let status = SyncStatus.shared
        let store = persistence.storeID(of: baby)
        let problem = status.lastShareError ?? status.problem(store)
        HStack(spacing: 10) {
            Image(systemName: problem == nil ? "checkmark.icloud" : "exclamationmark.icloud")
                .foregroundStyle(problem == nil ? Palette.sage : Palette.butter)
            VStack(alignment: .leading, spacing: 2) {
                if let problem {
                    Text(problem).font(.footnote).foregroundStyle(Palette.inkSoft)
                } else if status.sent(store) == nil, status.received(store) == nil {
                    Text(tr("Syncing through iCloud", "المزامنة عبر iCloud")).font(.footnote).foregroundStyle(Palette.inkSoft)
                }
                // Which way the last sync went: helps tell "not sent" from "not received" when sharing.
                if status.sent(store) != nil || status.received(store) != nil {
                    Text(tr("Sent \(time(status.sent(store))) · Received \(time(status.received(store)))",
                            "أُرسل \(time(status.sent(store))) · وصل \(time(status.received(store)))"))
                        .font(.footnote).foregroundStyle(Palette.inkSoft)
                }
            }
        }
        Button {
            guard !checking else { return }
            checking = true
            report = nil
            Task { report = await FamilyCheckup.run(for: baby); checking = false }
        } label: {
            HStack {
                Label(tr("Check the sync", "افحص المزامنة"), systemImage: "arrow.triangle.2.circlepath")
                Spacer()
                if checking { ProgressView() }
            }
        }
        if let report { checkupRows(report, sendingProblem: status.sendingProblem(store)) }
    }

    private func time(_ date: Date?) -> String { date?.formatted(date: .omitted, time: .shortened) ?? "–" }

    @ViewBuilder
    private func checkupRows(_ r: FamilyCheckup.Report, sendingProblem: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let problem = r.problem {
                Text(problem).foregroundStyle(Palette.alert)
            } else {
                Text(tr("Memories in iCloud: \(r.inCloud) · On this phone: \(r.here)", "الذكريات على iCloud: \(r.inCloud) · على هذا الجوال: \(r.here)"))
                    .foregroundStyle(Palette.ink)
                if r.matches {
                    Text(tr("Everything matches. If something is still missing, it hasn't left the other phone: open BabyMeter there and run this check.",
                            "كل شيء متطابق. إن كان هناك شيء ناقص فهو لم يخرج من الجوال الآخر: افتح بيبي ميتر هناك وشغّل هذا الفحص."))
                }
                if r.toReceive > 0 {
                    Text(tr("Not on this phone yet: \(r.toReceive). Keep the app open on Wi-Fi for a few minutes.", "لم يصل إلى هذا الجوال بعد: \(r.toReceive). أبقِ التطبيق مفتوحًا على الواي فاي بضع دقائق."))
                }
                if r.onlyHere > 0 {
                    Text(tr("Only on this phone: \(r.onlyHere). Not sent yet, or deleted on another phone.", "على هذا الجوال فقط: \(r.onlyHere). لم يُرسل بعد، أو حُذف من جوال آخر."))
                    if let sendingProblem { Text(sendingProblem).foregroundStyle(Palette.alert) }
                }
            }
        }
        .font(.footnote)
        .foregroundStyle(Palette.inkSoft)
    }

    /// This parent has their own copy of a baby beside the family's: what they add to it reaches nobody.
    @ViewBuilder
    private var otherBabyNote: some View {
        if !persistence.isParticipant(baby), let family = babies.first(where: { persistence.isParticipant($0) }) {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("You're on your own baby, \(baby.displayName). What you add here doesn't reach the family that shared \(family.displayName) with you.",
                        "أنت الآن على طفلك أنت، \(baby.displayName). ما تضيفه هنا لا يصل إلى العائلة التي شاركتك \(family.displayName)."))
                    .font(.footnote).foregroundStyle(Palette.inkSoft)
                Button(tr("Switch to the family's \(family.displayName)", "انتقل إلى \(family.displayName) المشترك مع العائلة")) {
                    state.selectedBabyURI = family.objectID.uriRepresentation().absoluteString
                    dismiss()
                }
                .font(.subheadline.weight(.semibold))
            }
        }
    }

    private func participantName(_ p: CKShare.Participant) -> String {
        if let components = p.userIdentity.nameComponents {
            let name = PersonNameComponentsFormatter().string(from: components)
            if !name.isEmpty { return name }
        }
        return p.userIdentity.lookupInfo?.emailAddress ?? p.userIdentity.lookupInfo?.phoneNumber ?? tr("Family member", "فرد من العائلة")
    }

    /// Creates (or repairs) the share, then opens the normal share sheet with a ready-to-send message.
    @MainActor
    private func invite() async {
        isPreparingShare = true
        shareError = nil
        defer { isPreparingShare = false }
        do {
            var (created, _) = try await persistence.shareBaby(baby, inviter: state.displayAuthor)
            // iCloud can take a few seconds to issue the link for a brand-new share.
            for _ in 0..<3 where created.url == nil {
                try await Task.sleep(for: .seconds(2))
                (created, _) = try await persistence.shareBaby(baby, inviter: state.displayAuthor)
            }
            share = created
            Task { await FamilyPush.update() }
            guard let url = created.url else {
                shareError = tr("iCloud didn't return a link yet. Try again in a moment.", "لم يُرجع iCloud رابطًا بعد. حاول بعد لحظة.")
                return
            }
            let message = tr("Join me on BabyMeter to follow \(baby.displayName) together. Tap the link to see and add moments, firsts and milestones:\n\(url.absoluteString)\n\nNo BabyMeter yet? Get it first: \(AppConfig.appStoreURL.absoluteString)",
                             "انضم إليّ على بيبي ميتر لنتابع \(baby.displayName) معًا. افتح الرابط لترى وتضيف اللحظات والأوائل والمهارات:\n\(url.absoluteString)\n\nليس لديك بيبي ميتر بعد؟ حمّله أولًا: \(AppConfig.appStoreURL.absoluteString)")
            ShareSheet.present([message]) { done in
                if done { Task { notificationsOn = await Reminders.requestPermission() } }
            }
        } catch {
            shareError = SyncStatus.describe(error)
        }
    }

    @MainActor
    private func openManage() async {
        guard let current = persistence.existingShare(for: baby) else { return }
        SharingPresenter.present(share: current, container: persistence.ckContainer, baby: baby) {
            share = persistence.existingShare(for: baby)
        }
    }

    /// Reads the share from iCloud, so the participant list is current.
    private func refreshShare() async {
        guard let cached = persistence.existingShare(for: baby) else { share = nil; return }
        share = cached
        if !persistence.isParticipant(baby),
           let fresh = try? await persistence.ckContainer.privateCloudDatabase.record(for: cached.recordID) as? CKShare {
            share = fresh
        }
    }

    // MARK: Babies

    private var babiesSection: some View {
        Section(tr("Babies", "الأطفال")) {
            ForEach(babies, id: \.objectID) { b in
                Button { editingBaby = ObjectSheet(b) } label: {
                    HStack(spacing: 12) {
                        BabyPhoto(data: b.photo, name: b.displayName, key: b.cacheKey, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.displayName).font(.headline).foregroundStyle(Palette.ink)
                            Text(b.age.text).font(.footnote).foregroundStyle(Palette.inkSoft)
                        }
                        Spacer()
                        if b == baby { Image(systemName: "checkmark").foregroundStyle(Palette.clay) }
                    }
                }
            }
            Button {
                state.requirePlus(.babies, isPremium: store.isPremium) { addingBaby = true }
            } label: {
                HStack {
                    Label(tr("Add another baby", "أضف طفلًا آخر"), systemImage: "plus")
                    Spacer()
                    if !store.isPremium { PlusBadge() }
                }
            }
        }
    }

    // MARK: Widget

    private var widgetSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label(tr("Add \(baby.displayName) to your Home Screen", "أضف \(baby.displayName) إلى الشاشة الرئيسية"), systemImage: "square.grid.2x2")
                    .font(.headline)
                Text(tr("Touch and hold your Home Screen → tap Edit → Add Widget → search BabyMeter. Lock Screen widgets work too.",
                        "اضغط مطولًا على الشاشة الرئيسية ← تعديل ← إضافة أداة ← ابحث عن بيبي ميتر. تعمل أدوات شاشة القفل أيضًا."))
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
                if !store.isPremium {
                    Button(tr("Rotate memory photos on the widget with Plus", "بدّل صور الذكريات على الويدجت مع بلس")) { state.paywallReason = .widget }
                        .font(.footnote.weight(.semibold))
                }
            }
        } header: {
            Text(tr("Widget", "الويدجت"))
        }
    }

    // MARK: Plus

    private var plusSection: some View {
        Section(tr("BabyMeter Plus", "بيبي ميتر بلس")) {
            HStack {
                Text(tr("Your plan", "خطتك"))
                Spacer()
                Text(store.planDescription).foregroundStyle(store.isPremium ? Palette.sage : Palette.inkSoft)
            }
            if !store.isPremium {
                Button(tr("See Plus", "اكتشف بلس")) { state.paywallReason = .settings }
            } else if store.activeProductID != PlanKind.lifetime.productID {
                Button(tr("Manage subscription", "إدارة الاشتراك")) { store.openManageSubscriptions() }
            }
            Button(tr("Restore purchases", "استعادة المشتريات")) { restore() }
                .disabled(store.isPurchasing)
            Button(tr("Redeem a code", "استخدام رمز")) {
                awaitingCode = !store.isPremium
                showOfferCode = true
            }
        }
    }

    private func restore() {
        awaitingCode = false
        Task {
            if await store.restore() {
                plusNotice = tr("Your purchases are restored. Plus is active.", "تمت استعادة مشترياتك. بلس مفعّل الآن.")
            } else {
                plusNotice = store.errorMessage
                store.errorMessage = nil
            }
        }
    }

    /// Says the code worked, once Plus is on and Apple's sheet is out of the way.
    private func announceCode() {
        guard awaitingCode, store.isPremium, !showOfferCode else { return }
        awaitingCode = false
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            Haptics.success()
            plusNotice = tr("Your code worked. Plus is active.", "تم تفعيل الرمز. بلس مفعّل الآن.")
        }
    }

    // MARK: About

    private var aboutSection: some View {
        Section(tr("About", "حول")) {
            Button {
                if let url = URL(string: "https://apps.apple.com/app/id6804593309?action=write-review") { openURL(url) }
            } label: {
                Label(tr("Rate BabyMeter", "قيّم بيبي ميتر"), systemImage: "star")
            }
            ShareLink(item: AppConfig.appStoreURL,
                      message: Text(tr("The calmest baby app I've found — it tells you what's normal week by week.", "أهدأ تطبيق للأطفال جرّبته — يخبرك بما هو طبيعي أسبوعًا بأسبوع."))) {
                Label(tr("Share with a friend who's expecting", "شاركه مع صديقة تنتظر مولودًا"), systemImage: "gift")
            }
            NavigationLink {
                WhatsNewView()
                    .toolbar(.hidden, for: .navigationBar)
            } label: {
                Label(tr("What's new in \(ReleaseNotes.current.version)", "ما الجديد في \(ReleaseNotes.current.version)"), systemImage: "sparkles")
            }
            NavigationLink {
                SourcesView()
            } label: {
                Label(tr("Medical sources", "المصادر الطبية"), systemImage: "cross.case")
            }
            Button { openURL(AppConfig.privacyURL) } label: { Label(tr("Privacy", "الخصوصية"), systemImage: "lock") }
            Button { openURL(AppConfig.supportURL) } label: { Label(tr("Help & feedback", "المساعدة والملاحظات"), systemImage: "envelope") }
            HStack {
                Text(tr("Version", "الإصدار"))
                Spacer()
                Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    .foregroundStyle(Palette.inkSoft)
            }
        }
    }
}

// MARK: - Sharing controller

enum SharingPresenter {
    @MainActor
    static func present(share: CKShare, container: CKContainer, baby: Baby, onChange: @escaping () -> Void) {
        let controller = UICloudSharingController(share: share, container: container)
        controller.availablePermissions = [.allowReadWrite, .allowPrivate]
        let delegate = SharingDelegate.shared
        delegate.title = baby.displayName
        delegate.thumbnail = baby.photo.flatMap { ImageTools.jpeg($0, maxSide: 300) }
        delegate.isParticipant = Persistence.shared.isParticipant(baby)
        delegate.onChange = onChange
        controller.delegate = delegate

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let root = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController { top = presented }
        controller.popoverPresentationController?.sourceView = top.view
        top.present(controller, animated: true)
    }
}

final class SharingDelegate: NSObject, UICloudSharingControllerDelegate {
    static let shared = SharingDelegate()
    var title = ""
    var thumbnail: Data?
    var isParticipant = false
    var onChange: (() -> Void)?

    func cloudSharingController(_ csc: UICloudSharingController, failedToSaveShareWithError error: Error) {
        print("Share failed: \(error)")
    }

    func itemTitle(for csc: UICloudSharingController) -> String? { title }

    func itemThumbnailData(for csc: UICloudSharingController) -> Data? { thumbnail }

    func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
        DispatchQueue.main.async { self.onChange?() }
    }

    func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
        if isParticipant, let share = csc.share { Persistence.shared.purgeStoppedShare(share) }
        DispatchQueue.main.async { self.onChange?() }
    }
}

// MARK: - Baby profile

struct BabyProfileEditor: View {
    let baby: Baby?
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var birthDate = Date.now
    @State private var isGirl = true
    @State private var bornEarly = false
    @State private var weeks = 34
    @State private var photo: Data?
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        PhotoPickerButton(data: $photo) {
                            BabyPhoto(data: photo, name: name.isEmpty ? "?" : name, key: "editor-\(photo?.count ?? 0)", size: 110)
                                .overlay(alignment: .bottomTrailing) {
                                    Image(systemName: "camera.fill")
                                        .font(.footnote)
                                        .foregroundStyle(Palette.onAccent)
                                        .frame(width: 32, height: 32)
                                        .background(Palette.clay, in: Circle())
                                }
                        }
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }
                Section {
                    TextField(tr("Name", "الاسم"), text: $name)
                    DatePicker(tr("Birthday", "تاريخ الميلاد"), selection: $birthDate, in: (Calendar.current.date(byAdding: .year, value: -6, to: .now) ?? .distantPast)...Date.now, displayedComponents: .date)
                    Picker(tr("Sex", "الجنس"), selection: $isGirl) {
                        Text(tr("Girl", "بنت")).tag(true)
                        Text(tr("Boy", "ولد")).tag(false)
                    }
                    Toggle(tr("Born before 37 weeks", "وُلد قبل الأسبوع 37"), isOn: $bornEarly)
                    if bornEarly {
                        Stepper(tr("Born at \(weeks) weeks", "وُلد في الأسبوع \(weeks)"), value: $weeks, in: 23...36)
                    }
                }
            }
            .navigationTitle(baby == nil ? tr("New baby", "طفل جديد") : tr("Edit profile", "تعديل الملف"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Save", "حفظ")) { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let baby {
                    name = baby.name ?? ""
                    birthDate = baby.birth
                    isGirl = baby.isGirl
                    bornEarly = baby.weeksAtBirth < 37
                    weeks = bornEarly ? baby.weeksAtBirth : 34
                    photo = baby.photo
                }
            }
        }
    }

    private func save() {
        let p = Persistence.shared
        let target = baby ?? p.newBaby()
        target.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        target.birthDate = birthDate
        target.sex = isGirl ? "girl" : "boy"
        target.gestationalWeeks = Int16(bornEarly ? weeks : 40)
        target.photo = photo
        p.save()
        target.objectWillChange.send()
        if baby == nil { state.selectedBabyURI = target.objectID.uriRepresentation().absoluteString }
        WidgetBridge.update(baby: target, isPremium: store.isPremium)
        Task { await Reminders.reschedule(for: target, enabled: state.remindersOn) }
        dismiss()
    }
}

// MARK: - Sources

struct SourcesView: View {
    private let links: [(String, String)] = [
        ("CDC · Milestone checklists", "https://www.cdc.gov/act-early/milestones/index.html"),
        ("WHO · Child Growth Standards", "https://www.who.int/tools/child-growth-standards"),
        ("AAP · HealthyChildren.org", "https://www.healthychildren.org"),
        ("CDC · Infant and toddler health", "https://www.cdc.gov/parents/infants/index.html"),
    ]

    var body: some View {
        List {
            Section(tr("Read the sources", "اقرأ المصادر")) {
                ForEach(links, id: \.1) { title, url in
                    if let u = URL(string: url) {
                        Link(destination: u) { Label(title, systemImage: "arrow.up.right.square") }
                    }
                }
            }
            Section {
                Text(tr("Milestones: CDC & AAP \"Learn the Signs. Act Early.\" checklists, revised 2022.", "المهارات: قوائم CDC وAAP «تعلّم العلامات. تصرّف مبكرًا»، مراجعة 2022."))
                Text(tr("Growth: WHO Child Growth Standards (weight-for-age, length/height-for-age, head circumference-for-age).", "النمو: معايير نمو الطفل لمنظمة الصحة العالمية (الوزن للعمر، الطول للعمر، محيط الرأس للعمر)."))
                Text(tr("\"Is this normal?\" and safety signs: American Academy of Pediatrics (HealthyChildren.org) and CDC guidance.", "«هل هذا طبيعي؟» وعلامات الخطر: الأكاديمية الأمريكية لطب الأطفال (HealthyChildren.org) وإرشادات CDC."))
                Text(tr("Corrected age for babies born before 37 weeks is used until 24 months, as in pediatric practice.", "يُعتمد العمر المصحّح للأطفال المولودين قبل الأسبوع 37 حتى عمر 24 شهرًا، كما في الممارسة الطبية."))
            } footer: {
                Text(tr("BabyMeter provides general information and is not a medical device or a substitute for your doctor.", "يقدّم بيبي ميتر معلومات عامة، وليس جهازًا طبيًا ولا بديلًا عن طبيبك."))
            }
        }
        .scrollContentBackground(.hidden)
        .background(PaperBackground())
        .navigationTitle(tr("Medical sources", "المصادر الطبية"))
    }
}
