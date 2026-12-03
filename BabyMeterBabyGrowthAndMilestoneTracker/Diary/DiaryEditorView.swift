import SwiftUI
import SwiftData
import PhotosUI

struct DiaryEditorView: View {
    let baby: Baby
    var entry: DiaryEntry?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var title: String
    @State private var story: String
    @State private var date: Date
    @State private var selectedTags: Set<String>
    @State private var customTag = ""
    @State private var favorite: Bool
    @State private var attachments: [MediaAttachment] = []
    @State private var existingImage: UIImage?
    @State private var removeExistingPhoto = false
    @State private var error: String?
    @State private var saving = false
    private let quickTags = ["Firsts", "Funny", "Sweet", "Family", "Milestone moment", "Everyday"]

    init(baby: Baby, entry: DiaryEntry? = nil) {
        self.baby = baby; self.entry = entry
        _title = State(initialValue: entry?.title ?? ""); _story = State(initialValue: entry?.body ?? "")
        _date = State(initialValue: entry?.date ?? .now); _selectedTags = State(initialValue: Set(entry?.tags ?? []))
        _favorite = State(initialValue: entry?.isFavorite ?? false)
    }

    var body: some View {
        NavigationStack { Form {
            Section("Memory") {
                TextField("Title", text: $title).textInputAutocapitalization(.sentences)
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                TextField("Write the story…", text: $story, axis: .vertical).lineLimit(5...14)
            }
            Section("Quick tags") {
                ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(quickTags, id: \.self) { tag in Button(tag) { toggle(tag) }.buttonStyle(.borderedProminent).tint(selectedTags.contains(tag) ? baby.theme.accentColor : .gray.opacity(0.25)) } } }
                HStack { TextField("Add a custom tag", text: $customTag); Button("Add") { addCustomTag() }.disabled(customTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
                if !selectedTags.isEmpty { FlowTags(tags: selectedTags.sorted(), remove: { selectedTags.remove($0) }) }
                Toggle("Favorite", isOn: $favorite)
            }
            Section("Media") {
                if let image = removeExistingPhoto ? nil : existingImage { BabyMeterMediaDisplay(mediaItems: [], fallbackImage: image) }
                if existingImage != nil && !removeExistingPhoto { Button("Remove photo", role: .destructive) { removeExistingPhoto = true } }
                MediaAttachmentPicker(attachments: $attachments)
            }
            if let error { Text(error).foregroundStyle(.red).accessibilityLabel("Error: \(error)") }
        }
        .navigationTitle(entry == nil ? "New Diary Entry" : "Edit Diary Entry").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button(entry == nil ? "Save" : "Save Changes") { save() }.disabled(saving) } }
        .task { if let data = await DiaryPhotoStore.shared.data(named: entry?.photoFilename) { existingImage = UIImage(data: data) }; attachments = MediaAttachmentCodec.decode(entry?.mediaAttachmentsData ?? Data()) }
        .tint(baby.theme.accentColor) }
    }
    private func toggle(_ tag: String) { if selectedTags.contains(tag) { selectedTags.remove(tag) } else { selectedTags.insert(tag) } }
    private func addCustomTag() { let tag = customTag.trimmingCharacters(in: .whitespacesAndNewlines); if !tag.isEmpty { selectedTags.insert(tag); customTag = "" } }
    private func save() {
        if let message = DiaryStore.validationMessage(title: title, body: story) { error = message; return }
        saving = true
        Task { do {
            var filename = entry?.photoFilename
            if removeExistingPhoto { await DiaryPhotoStore.shared.delete(filename); filename = nil }
            let value = entry ?? DiaryEntry(babyID: baby.id, title: title)
            value.title = title.trimmingCharacters(in: .whitespacesAndNewlines); value.body = story; value.date = date
            value.tags = selectedTags.sorted(); value.isFavorite = favorite; value.photoFilename = filename
            value.mediaAttachmentsData = MediaAttachmentCodec.encode(attachments); value.updatedAt = .now
            if entry == nil { context.insert(value) }; try context.save(); dismiss()
        } catch { self.error = error.localizedDescription; saving = false } }
    }
}

private struct FlowTags: View {
    let tags: [String]; let remove: (String) -> Void
    var body: some View { ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(tags, id: \.self) { tag in Button { remove(tag) } label: { Label(tag, systemImage: "xmark.circle.fill") }.buttonStyle(.borderless) } } } }
}

#Preview("Editor") { DiaryEditorView(baby: Baby(name: "Noah", sex: "male", dateOfBirth: .now)).modelContainer(for: [Baby.self, DiaryEntry.self], inMemory: true) }
