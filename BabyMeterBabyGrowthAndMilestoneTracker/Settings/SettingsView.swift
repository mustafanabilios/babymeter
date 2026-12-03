import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {
    @Bindable var baby: Baby
    var babies: [Baby]
    var onSelectBaby: (Baby) -> Void
    var onBabyAdded: (Baby) -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var timelineMoments: [TimelineMoment]
    @AppStorage(AppStorageKey.theme) private var themeRaw = AppTheme.system.rawValue
    @AppStorage(AppStorageKey.unitSystem) private var unitSystemRaw = UnitSystem.metric.rawValue
    @AppStorage(AppStorageKey.hasCompletedOnboarding) private var hasCompletedOnboarding = true
    @AppStorage(AppStorageKey.milestoneRemindersEnabled) private var milestoneRemindersEnabled = true
    @AppStorage(AppStorageKey.dailyCheckInReminderEnabled) private var checkInReminderEnabled = false
    @AppStorage(AppStorageKey.dailyCheckInReminderTime) private var checkInReminderSeconds = 19.0 * 3600
    @AppStorage(AppStorageKey.parentTipReminderEnabled) private var parentTipReminderEnabled = false
    @AppStorage(AppStorageKey.parentTipReminderTime) private var parentTipReminderSeconds = 10.0 * 3600
    @AppStorage(AppStorageKey.notificationHistoryRetention) private var historyRetentionRaw = LocalRetentionPolicy.Duration.sixMonths.rawValue
    @AppStorage(AppStorageKey.contextualTipsEnabled) private var contextualTips = true
    @AppStorage(AppStorageKey.growthStoryPeriod) private var storyPeriod = "all"
    @AppStorage(AppStorageKey.growthStoryIncludePhotos) private var storyPhotos = true
    @AppStorage(AppStorageKey.notificationMasterEnabled) private var notificationMaster = true
    @AppStorage(AppStorageKey.weeklyRecapEnabled) private var weeklyRecap = true
    @AppStorage(AppStorageKey.memoryReminderEnabled) private var memoryReminder = false
    @AppStorage(AppStorageKey.notificationPreferredTime) private var preferredTime = 9.0 * 3600
    @AppStorage(AppStorageKey.quietHoursStart) private var quietStart = 21
    @AppStorage(AppStorageKey.quietHoursEnd) private var quietEnd = 8
    @AppStorage(AppStorageKey.lowFrequencySummary) private var lowFrequencySummary = false
    @AppStorage(AppStorageKey.widgetShowPhoto) private var widgetPhoto = false
    @AppStorage(AppStorageKey.widgetShowActivity) private var widgetActivity = true
    @AppStorage(AppStorageKey.widgetShowMilestone) private var widgetMilestone = true
    @AppStorage(AppStorageKey.widgetCheckInShortcut) private var widgetCheckIn = true
    @AppStorage(AppStorageKey.widgetHideLockDetails) private var widgetPrivate = true
    private var parentTipReminderTime: Date { Calendar.current.startOfDay(for: .now).addingTimeInterval(parentTipReminderSeconds) }
    private var checkInReminderTime: Date {
        Calendar.current.startOfDay(for: .now).addingTimeInterval(checkInReminderSeconds)
    }
    @State private var store = StoreManager.shared
    @State private var showDeleteConfirm = false
    @State private var showNotificationsDeniedAlert = false
    @State private var showAddBaby = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                BabyProfileSwitcherStrip(
                    babies: babies,
                    selectedBaby: baby,
                    onSelectBaby: onSelectBaby,
                    onAddBaby: { showAddBaby = true }
                )
                Form {
                    profileSection
                    themeSection
                    appearanceSection
                    contextSection
                    growthStorySection
                    remindersSection
                    widgetSection
                    privacySection
                    subscriptionSection
                    accountSection
                    aboutSection
                }
            }
            .navigationTitle("Settings")
        }
        .sheet(isPresented: $showAddBaby) {
            AddBabyView(onCreated: onBabyAdded)
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .task { await store.refreshEntitlements() }
        .alert("Notifications are turned off", isPresented: $showNotificationsDeniedAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow notifications in iOS Settings to get gentle reminders about \(baby.name)'s upcoming milestones.")
        }
    }

    private var profileSection: some View {
        Section("Baby profile") {
            TextField("Name", text: $baby.name)
            Picker("Sex", selection: $baby.sex) {
                Text("Girl").tag("female")
                Text("Boy").tag("male")
            }
            DatePicker("Date of birth", selection: $baby.dateOfBirth, in: ...Date.now, displayedComponents: .date)
            Toggle("Hospitalized before", isOn: $baby.wasHospitalized)
            Toggle("Has diagnosed condition", isOn: $baby.hasDiagnosedCondition)
            Picker("Feeding method", selection: Binding(get: { baby.feedingMethod ?? "breastfed" }, set: { baby.feedingMethod = $0 })) {
                Text("Breastfed").tag("breastfed")
                Text("Formula").tag("formula")
                Text("Mixed").tag("mixed")
            }
        }
        .onChange(of: baby.name) { _, _ in try? modelContext.save() }
        .onChange(of: baby.dateOfBirth) { _, _ in
            try? modelContext.save()
            Task { await MilestoneNotificationManager.shared.refreshReminders(for: baby, enabled: milestoneRemindersEnabled) }
        }
    }

    private var themeSection: some View {
        Section {
            ThemePickerGrid(selectedThemeID: $baby.themeID)
        } header: {
            Text("\(baby.name)'s color theme")
        } footer: {
            Text("Pick a gradient that feels like \(baby.name) — it colors their avatar and touches of the app while their profile is active.")
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
        }
        .onChange(of: baby.themeID) { _, _ in try? modelContext.save() }
    }

    private var contextSection: some View {
        Section("Contextual suggestions") {
            Toggle("Show contextual parent tips", isOn: $contextualTips)
            Button("Reset \(baby.name)’s tip history") { resetTipHistory() }
        }
    }
    private var growthStorySection: some View {
        Section("Growth Story defaults") {
            Picker("Period", selection: $storyPeriod) {
                Text("All time").tag("all")
                Text("First year").tag("firstYear")
                Text("This year").tag("year")
            }
            Toggle("Include photos", isOn: $storyPhotos)
        }
    }

    private var widgetSection: some View {
        Section("Home Screen Widget") {
            Toggle("Show baby avatar", isOn: $widgetPhoto)
            Toggle("Show today’s Activity", isOn: $widgetActivity)
            Toggle("Show upcoming milestone", isOn: $widgetMilestone)
            Toggle("Show Add Moment shortcut", isOn: $widgetCheckIn)
            Toggle("Hide personal details", isOn: $widgetPrivate)
            Text("Changes update the Small and Medium widgets automatically. BabyMeter never shows diary or health notes there.")
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
        }
        .onChange(of: widgetPhoto) { _, _ in refreshWidget() }
        .onChange(of: widgetActivity) { _, _ in refreshWidget() }
        .onChange(of: widgetMilestone) { _, _ in refreshWidget() }
        .onChange(of: widgetCheckIn) { _, _ in refreshWidget() }
        .onChange(of: widgetPrivate) { _, _ in refreshWidget() }
    }

    private var privacySection: some View {
        Section("Privacy") {
            Label("Baby data and photos stay on this device", systemImage: "lock.shield")
            Text("BabyMeter sends only anonymous feature events. Names, birth dates, notes, questions, answers, and photos are never included.")
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
        }
    }

    private var parentTipTimeBinding: Binding<Date> {
        Binding(
            get: { parentTipReminderTime },
            set: { value in parentTipReminderSeconds = reminderSeconds(from: value, fallbackHour: 10) }
        )
    }

    private var checkInTimeBinding: Binding<Date> {
        Binding(
            get: { checkInReminderTime },
            set: { value in checkInReminderSeconds = reminderSeconds(from: value, fallbackHour: 19) }
        )
    }

    private func reminderSeconds(from value: Date, fallbackHour: Int) -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: value)
        let hours = (parts.hour ?? fallbackHour) * 3600
        let minutes = (parts.minute ?? 0) * 60
        return Double(hours + minutes)
    }

    private var remindersSection: some View {
        Section {
            Toggle("Allow app notifications", isOn: $notificationMaster)
            Toggle("Weekly recap", isOn: $weeklyRecap).disabled(!notificationMaster)
            Toggle("Memory reminders", isOn: $memoryReminder).disabled(!notificationMaster)
            Toggle("Low-frequency summary", isOn: $lowFrequencySummary).disabled(!notificationMaster)
            Stepper("Quiet hours start: \(quietStart):00", value: $quietStart, in: 0...23)
            Stepper("Quiet hours end: \(quietEnd):00", value: $quietEnd, in: 0...23)
            DatePicker("Preferred time", selection: Binding(get: { Calendar.current.startOfDay(for: .now).addingTimeInterval(preferredTime) }, set: { preferredTime = $0.timeIntervalSince(Calendar.current.startOfDay(for: $0)) }), displayedComponents: .hourAndMinute)
            Button("Open iOS notification settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            Toggle("Parent Tip Reminder", isOn: $parentTipReminderEnabled)
                .onChange(of: parentTipReminderEnabled) { _, enabled in Task { let ok = await ParentTipNotificationManager.refresh(enabled: enabled, time: parentTipReminderTime); if !ok { parentTipReminderEnabled = false; showNotificationsDeniedAlert = true } } }
            if parentTipReminderEnabled {
                DatePicker(
                    "Parent Tip Time",
                    selection: parentTipTimeBinding,
                    displayedComponents: .hourAndMinute
                )
                    .onChange(of: parentTipReminderSeconds) { _, _ in Task { _ = await ParentTipNotificationManager.refresh(enabled: true, time: parentTipReminderTime) } }
            }
            Toggle("Daily Check-in Reminder", isOn: $checkInReminderEnabled)
                .onChange(of: checkInReminderEnabled) { _, enabled in
                    Task {
                        let scheduled = await DailyCheckInNotificationManager.refresh(enabled: enabled, time: checkInReminderTime)
                        if !scheduled { checkInReminderEnabled = false; showNotificationsDeniedAlert = true }
                    }
                }
            if checkInReminderEnabled {
                DatePicker(
                    "Reminder Time",
                    selection: checkInTimeBinding,
                    displayedComponents: .hourAndMinute
                )
                .onChange(of: checkInReminderSeconds) { _, _ in Task { _ = await DailyCheckInNotificationManager.refresh(enabled: true, time: checkInReminderTime) } }
            }
            NavigationLink { NotificationHistoryView(babyID: baby.id) } label: { Label("Notification History", systemImage: "bell.badge") }
            Picker("Keep notification history", selection: $historyRetentionRaw) {
                ForEach(LocalRetentionPolicy.Duration.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .onChange(of: historyRetentionRaw) { _, value in
                let duration = LocalRetentionPolicy.Duration(rawValue: value) ?? .sixMonths
                try? LocalRetentionService.pruneNotificationHistory(in: modelContext, duration: duration)
            }
            Toggle("Milestone Reminders", isOn: $milestoneRemindersEnabled)
                .onChange(of: milestoneRemindersEnabled) { _, isOn in
                    Task {
                        if isOn {
                            let granted = await MilestoneNotificationManager.shared.requestAuthorization()
                            if granted {
                                await MilestoneNotificationManager.shared.refreshReminders(for: baby, enabled: true)
                            } else {
                                milestoneRemindersEnabled = false
                                showNotificationsDeniedAlert = true
                            }
                        } else {
                            await MilestoneNotificationManager.shared.cancelAllReminders()
                        }
                    }
                }
        } header: {
            Text("Notifications")
        } footer: {
            Text("Get a gentle nudge around the time \(baby.name) may reach the next milestone — timed from the same milestone data shown on the Dashboard.")
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
        }
    }

    private var appearanceSection: some View {
        Section("Appearance") {
            Picker("Theme", selection: $themeRaw) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.displayName).tag(theme.rawValue)
                }
            }
            Picker("Units", selection: $unitSystemRaw) {
                ForEach(UnitSystem.allCases) { unit in
                    Text(unit.displayName).tag(unit.rawValue)
                }
            }
        }
    }

    private var subscriptionSection: some View {
        Section {
            SubscriptionStatusView(store: store) { showPaywall = true }
        } header: {
            Text("Subscription")
        } footer: {
            Text("Subscriptions are managed by Apple. A BabyMeter trial never starts a paid plan automatically.")
        }
    }

    private var accountSection: some View {
        Section("Account") {
            Button("Delete \(baby.name)'s Profile & Data", role: .destructive) { showDeleteConfirm = true }
                .confirmationDialog("This will permanently delete all of \(baby.name)'s data.", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                    Button("Delete Everything", role: .destructive) { deleteBabyProfile() }
                    Button("Cancel", role: .cancel) {}
                }
        }
    }

    private var aboutSection: some View {
        Section("Support & Legal") {
            Text("BabyMeter is educational and never a substitute for medical care. Always talk to your pediatrician with any concerns.")
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
            LabeledContent("Contact", value: "support@babymeter.app")
        }
    }

    private func refreshWidget() {
        let count = timelineMoments.filter { $0.babyID == baby.id && !$0.isHidden }.count
        WidgetSnapshotStore.write(baby: baby, storyCount: count)
    }

    private func resetTipHistory() {
        let babyID = baby.id
        let descriptor = FetchDescriptor<TipInteraction>(
            predicate: #Predicate { $0.babyID == babyID }
        )
        guard let interactions = try? modelContext.fetch(descriptor) else { return }
        interactions.forEach(modelContext.delete)
        try? modelContext.save()
    }

    private func deleteBabyProfile() {
        let deletedID = baby.id
        let babyToDelete = baby
        Task {
            await MilestoneNotificationManager.shared.cancelReminders(for: babyToDelete)
            modelContext.delete(babyToDelete)
            try? modelContext.save()
            let remaining = try? modelContext.fetch(FetchDescriptor<Baby>())
            if (remaining ?? []).isEmpty {
                hasCompletedOnboarding = false
            } else if UserDefaults.standard.string(forKey: AppStorageKey.selectedBabyID) == deletedID.uuidString {
                // Fall back to another profile; MainTabView re-resolves this automatically.
                UserDefaults.standard.removeObject(forKey: AppStorageKey.selectedBabyID)
            }
        }
    }
}
