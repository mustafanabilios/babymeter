import SwiftUI
import SwiftData
import PhotosUI

struct DailyCheckInEditor: View {
    @Bindable var baby: Baby
    let checkIn: DailyCheckIn?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var moments: Set<String> = []
    @State private var attachments: [MediaAttachment] = []
    @State private var existingImage: UIImage?
    @State private var removePhoto = false
    @State private var addToMemories = false
    @State private var showSaved = false
    @State private var deleteChoice = false
    private var selectedPrompt: DailyCheckInPrompt {
        if let checkIn { return DailyCheckInPrompt(id: checkIn.promptID, text: checkIn.prompt) }
        return DailyCheckInPromptProvider.prompt(babyID: baby.id, date: .now, birthDate: baby.dateOfBirth)
    }
    private var prompt: String { selectedPrompt.text }

    var body: some View {
        Form {
            Section {
                Text(prompt).font(.bmHeading(22)).foregroundStyle(BMColor.textPrimary)
                Text("\(Date.now.formatted(date: .complete, time: .omitted)) · \(baby.name) · \(AgeFormatter.label(for: baby.dateOfBirth, on: .now))")
                    .font(.bmBody(13)).foregroundStyle(BMColor.textSecondary)
            }
            Section("Today’s moments") {
                ForEach(CheckInMoment.allCases) { moment in
                    Button { toggle(moment.rawValue) } label: {
                        Label(moment.title, systemImage: moments.contains(moment.rawValue) ? "checkmark.circle.fill" : moment.icon)
                    }.foregroundStyle(moments.contains(moment.rawValue) ? baby.theme.accentColor : BMColor.textPrimary)
                }
            }
            Section("A little note (optional)") { TextField("What would you like to remember?", text: $note, axis: .vertical).lineLimit(3...10) }
            Section("Media (optional)") {
                if let image = previewImage { BabyMeterMediaDisplay(mediaItems: [], fallbackImage: image) }
                if previewImage != nil { Button("Remove photo", role: .destructive) { removePhoto = true } }
                MediaAttachmentPicker(attachments: $attachments)
                Toggle("Save this as a memory", isOn: $addToMemories)
            }
            if checkIn != nil { Section { Button("Delete Check-in", role: .destructive) { deleteChoice = true } } }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Today’s Check-in")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { NavigationLink("See past check-ins") { CheckInHistoryView(baby: baby) } }
            ToolbarItem(placement: .confirmationAction) { Button(addToMemories ? "Save today’s moment" : "Just check in for today") { Task { await save() } } }
        }
        .onAppear { load() }
        .alert("Check-in saved", isPresented: $showSaved) { Button("Done") { dismiss() } } message: { Text("A small piece of today is now part of your baby’s story.") }
        .confirmationDialog("Delete this check-in?", isPresented: $deleteChoice, titleVisibility: .visible) {
            if checkIn?.linkedMemoryID != nil { Button("Delete Check-in, Keep Memory", role: .destructive) { delete(retainMemory: true) }; Button("Delete Check-in and Memory", role: .destructive) { delete(retainMemory: false) } }
            else { Button("Delete Check-in", role: .destructive) { delete(retainMemory: false) } }
        } message: { Text("Milestones and progress are never affected.") }
    }

    private var previewImage: UIImage? { removePhoto ? nil : existingImage }
    private func toggle(_ value: String) { if moments.contains(value) { moments.remove(value) } else { moments.insert(value) } }
    private func load() {
        guard let checkIn else { return }
        note = checkIn.note
        moments = Set(checkIn.momentTypes)
        addToMemories = checkIn.linkedMemoryID != nil
        attachments = MediaAttachmentCodec.decode(checkIn.mediaAttachmentsData)
        Task { existingImage = await MemoryPhotoStore.shared.thumbnail(named: checkIn.photoFilename, legacy: Data()) }
    }

    @MainActor private func save() async {
        do {
            let item = try DailyCheckInStore.upsert(in: context, baby: baby, prompt: selectedPrompt, note: note, moments: Array(moments))
            let oldFile = item.photoFilename
            let previouslyLinkedMemory = linkedMemory(for: item)
            if removePhoto { item.photoFilename = nil }
            item.mediaAttachmentsData = MediaAttachmentCodec.encode(attachments)
            DailyCheckInMemoryLinker.synchronize(checkIn: item, baby: baby, requested: addToMemories, in: context)
            try context.save()
            let oldFileStillOwned = baby.photoMemories.contains { $0.photoFilename == oldFile }
            if oldFile != item.photoFilename && !oldFileStillOwned && previouslyLinkedMemory?.photoFilename != oldFile { await MemoryPhotoStore.shared.delete(oldFile) }
            showSaved = true
        } catch { NSLog("BabyMeter: check-in save failed: \(error)") }
    }

    private func linkedMemory(for item: DailyCheckIn) -> PhotoMemory? { guard let id = item.linkedMemoryID else { return nil }; return baby.photoMemories.first { $0.id == id } }
    private func delete(retainMemory: Bool) {
        guard let item = checkIn else { return }
        let file = item.photoFilename
        let memory = linkedMemory(for: item)
        if !retainMemory, let memory { context.delete(memory) }
        context.delete(item)
        try? context.save()
        if !retainMemory || memory == nil { Task { await MemoryPhotoStore.shared.delete(file) } }
        dismiss()
    }
}
