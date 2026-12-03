import SwiftUI
import PhotosUI
import SwiftData

struct AddMemorySheet: View {
    @Bindable var baby: Baby
    var memory: PhotoMemory? = nil
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var attachments: [MediaAttachment] = []
    @State private var existingImage: UIImage?
    @State private var removeExistingPhoto = false
    @State private var title = ""
    @State private var note = ""
    @State private var selectedTags: Set<String> = []
    @State private var date = Date.now
    @State private var isFavorite = false
    @State private var confirmingDelete = false
    private let quickTags = ["Firsts", "Funny", "Sweet", "Family", "Everyday", "Milestone moment"]
    private var hasMedia: Bool { !attachments.isEmpty || (!removeExistingPhoto && (memory?.photoFilename != nil || !(memory?.photoData.isEmpty ?? true))) }
    private var ageLabel: String { AgeFormatter.label(for: baby.dateOfBirth, on: date) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Media (optional)") {
                    if !removeExistingPhoto, let existingImage { BabyMeterMediaDisplay(mediaItems: [], fallbackImage: existingImage) }
                    if existingImage != nil && !removeExistingPhoto { Button("Remove photo", role: .destructive) { removeExistingPhoto = true } }
                    MediaAttachmentPicker(attachments: $attachments)
                }
                Section("Moment") {
                    TextField("Title (optional)", text: $title)
                    DatePicker("Date", selection: $date, in: baby.dateOfBirth...Date.now, displayedComponents: .date)
                    LabeledContent("Baby's age", value: ageLabel)
                    TextField("What made this moment special?", text: $note, axis: .vertical).lineLimit(3...8)
                    Toggle("Favorite", isOn: $isFavorite)
                }
                Section("Quick tags") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack { ForEach(quickTags, id: \.self) { tag in tagButton(tag) } }
                    }
                }
                if !MemoryStore.isValid(note: note, hasPhoto: hasMedia) { Text("Add a photo or video, or write a note to save this memory.").foregroundStyle(.secondary) }
                if memory != nil { Section { Button("Delete Memory", role: .destructive) { confirmingDelete = true } } }
            }
            .navigationTitle(memory == nil ? "Add Memory" : "Edit Memory")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } }.disabled(!MemoryStore.isValid(note: note, hasPhoto: hasMedia)) } }
            .onAppear { guard let memory else { return }; title = memory.title ?? ""; note = memory.note ?? ""; date = memory.date; selectedTags = Set(memory.tags); isFavorite = memory.isFavorite; attachments = MediaAttachmentCodec.decode(memory.mediaAttachmentsData); Task { existingImage = await MemoryPhotoStore.shared.thumbnail(named: memory.photoFilename, legacy: memory.photoData, maxPixels: 1200) } }
            .confirmationDialog("Delete this memory?", isPresented: $confirmingDelete, titleVisibility: .visible) { Button("Delete Memory", role: .destructive) { deleteMemory() } } message: { Text("This cannot be undone.") }
        }
    }

    private func tagButton(_ tag: String) -> some View {
        Button(tag) {
            if selectedTags.contains(tag) { selectedTags.remove(tag) } else { selectedTags.insert(tag) }
        }.buttonStyle(.borderedProminent).tint(selectedTags.contains(tag) ? baby.theme.accentColor : .gray.opacity(0.35))
    }

    @MainActor private func save() async {
        let item = memory ?? PhotoMemory(ageAtMoment: ageLabel, babyID: baby.id)
        let oldFile = item.photoFilename
        if removeExistingPhoto { item.photoFilename = nil; item.photoData = Data() }
        item.mediaAttachmentsData = MediaAttachmentCodec.encode(attachments)
        item.babyID = baby.id; item.title = title.isEmpty ? nil : title; item.note = note.isEmpty ? nil : note
        item.date = date; item.ageAtMoment = ageLabel; item.updatedAt = .now; item.isFavorite = isFavorite; item.tags = quickTags.filter(selectedTags.contains)
        if memory == nil { baby.photoMemories.append(item) }
        do { try modelContext.save(); if removeExistingPhoto, oldFile != item.photoFilename { await MemoryPhotoStore.shared.delete(oldFile) }; dismiss() } catch { if item.photoFilename != oldFile { await MemoryPhotoStore.shared.delete(item.photoFilename) } }
    }
    private func deleteMemory() { guard let memory else { return }; let file = memory.photoFilename; modelContext.delete(memory); try? modelContext.save(); Task { await MemoryPhotoStore.shared.delete(file) }; dismiss() }
}
