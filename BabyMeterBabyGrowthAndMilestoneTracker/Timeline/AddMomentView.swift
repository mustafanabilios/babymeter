import SwiftUI
import SwiftData
import PhotosUI

struct AddMomentView: View {
    let baby: Baby
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var mode: TimelineMomentKind?
    @State private var title = ""
    @State private var note = ""
    @State private var tags = ""
    @State private var date = Date.now
    @State private var milestoneID = ""
    @State private var attachments: [MediaAttachment] = []
    @State private var saving = false
    @State private var saved = false
    @State private var isFavorite = false
    @State private var saveError: String?
    private let analytics: any AnalyticsTracking = LocalAnalyticsTracker()
    private let initialActivityID: String?

    init(baby: Baby, initialMode: TimelineMomentKind? = nil, activityID: String? = nil, initialTitle: String = "") {
        self.baby = baby
        self.initialActivityID = activityID
        _mode = State(initialValue: initialMode)
        _title = State(initialValue: initialTitle)
    }

    var body: some View { NavigationStack { Group { if saved { confirmation } else if let mode { editor(mode) } else { chooser } }.navigationTitle(mode == nil ? "Add a moment" : modeTitle).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }.alert("Moment wasn’t saved", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) { Button("OK", role: .cancel) { saveError = nil } } message: { Text(saveError ?? "") } } }
    private var chooser: some View { List { choice(.moment, "Quick moment", "A photo, a note, or a little thing you want to remember.", "sparkles"); choice(.checkIn, "Daily check-in", "What was your baby’s little moment today?", "heart.text.clipboard"); choice(.diary, "Diary entry", "Write a little more about today.", "book"); choice(.milestone, "Milestone", "Celebrate something new.", "flag") } }
    private func choice(_ value: TimelineMomentKind, _ name: String, _ copy: String, _ icon: String) -> some View { Button { mode = value; analytics.track("add_moment_started", properties: ["kind": value.rawValue]) } label: { Label { VStack(alignment: .leading) { Text(name).font(.headline); Text(copy).font(.subheadline).foregroundStyle(.secondary) } } icon: { Image(systemName: icon).foregroundStyle(baby.theme.accentColor) } }.foregroundStyle(.primary).padding(.vertical, 6) }
    private func editor(_ mode: TimelineMomentKind) -> some View { Form { Section { if mode == .milestone { Picker("Milestone", selection: $milestoneID) { Text("Choose a milestone").tag(""); ForEach(MilestoneSeedData.all) { Text($0.description).tag($0.id) } } } else { TextField(mode == .checkIn ? "How was today?" : "Title", text: $title) }; TextField(mode == .diary ? "Write what you want to remember" : "Note", text: $note, axis: .vertical).lineLimit(3...10); DatePicker("Date", selection: $date, displayedComponents: .date); if mode == .checkIn { ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(["Smile", "New sound", "Movement", "Play", "Cuddle", "Feeding", "Calm moment", "Other"], id: \.self) { tag in Button(tag) { var values = Set(tags.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }); values.insert(tag); tags = values.sorted().joined(separator: ", ") }.buttonStyle(.bordered) } } } }; TextField("Tags, separated by commas", text: $tags); if mode == .diary { Toggle("Favorite", isOn: $isFavorite) } }; Section("Media") { MediaAttachmentPicker(attachments: $attachments) }; Section { Button(saving ? "Saving…" : "Save moment") { save(mode) }.disabled(saving || (mode == .milestone && milestoneID.isEmpty) || (mode != .milestone && title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && attachments.isEmpty)) } } }
    private var confirmation: some View { ContentUnavailableView { Label("A little moment saved.", systemImage: "checkmark.circle.fill") } description: { Text("Your baby’s story is beginning to grow.") } actions: { Button("View timeline") { dismiss() }.buttonStyle(.borderedProminent); Button("Add another moment") { reset() }; Button("Done") { dismiss() } } }
    private var modeTitle: String { switch mode { case .moment: "Quick moment"; case .checkIn: "Daily check-in"; case .diary: "Diary entry"; case .milestone: "Milestone"; default: "Add a moment" } }
    private func save(_ mode: TimelineMomentKind) {
        saving = true
        let displayTitle = mode == .milestone ? (MilestoneSeedData.all.first { $0.id == milestoneID }?.description ?? "Milestone") : title
        let item = TimelineMoment(babyID: baby.id, kind: mode, date: date, title: displayTitle, text: note,
                                  tags: tags.split(separator: ",").map(String.init), age: .make(birthDate: baby.dateOfBirth, momentDate: date))
        item.mediaAttachmentsData = MediaAttachmentCodec.encode(attachments)
        if mode == .milestone {
            let event = MilestoneEvent(milestoneId: milestoneID, achievedDate: date, note: note.isEmpty ? nil : note)
            event.mediaAttachmentsData = item.mediaAttachmentsData
            baby.milestoneEvents.append(event); item.milestoneID = milestoneID; item.linkedRecordID = event.id
        }
        item.isFavorite = isFavorite; item.activityID = initialActivityID; context.insert(item)
        do { try context.save(); saved = true; analytics.track("moment_saved", properties: ["kind": mode.rawValue]) }
        catch { context.delete(item); saveError = "Your private details stayed on this device. Please try again."; attachments.forEach { value in Task { await MediaAttachmentStore.shared.delete(value) } } }
        saving = false
    }
    private func reset() { mode = nil; title = ""; note = ""; tags = ""; date = .now; milestoneID = ""; attachments = []; saved = false }
}
