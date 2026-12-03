import SwiftUI
import SwiftData

struct MemoryDetailView: View {
    @Bindable var baby: Baby
    @Bindable var memory: PhotoMemory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var image: UIImage?
    @State private var attachments: [MediaAttachment] = []
    @State private var shareURLs: [URL] = []
    @State private var editing = false
    @State private var confirmingDelete = false
    @State private var sharing = false

    private var shareText: String {
        [memory.title, memory.note, "\(memory.date.formatted(date: .long, time: .omitted)) · \(AgeFormatter.label(for: baby.dateOfBirth, on: memory.date))", memory.tags.isEmpty ? nil : memory.tags.map { "#\($0)" }.joined(separator: " ")].compactMap { $0 }.joined(separator: "\n")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if image != nil || !attachments.isEmpty {
                    BabyMeterMediaDisplay(mediaItems: attachments, fallbackImage: image)
                }
                Text(memory.title ?? memory.ageAtMoment).font(.bmHeading(28))
                Text("\(memory.date.formatted(date: .long, time: .omitted)) · \(AgeFormatter.label(for: baby.dateOfBirth, on: memory.date))").foregroundStyle(.secondary)
                if let note = memory.note { Text(note).font(.bmBody(16)).textSelection(.enabled) }
                if !memory.tags.isEmpty { Text(memory.tags.map { "#\($0)" }.joined(separator: "  ")).foregroundStyle(baby.theme.accentColor) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
        }
        .background(BMColor.background).navigationTitle("Memory").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItemGroup(placement: .topBarTrailing) {
            Button { memory.isFavorite.toggle(); memory.updatedAt = .now; try? context.save() } label: { Image(systemName: memory.isFavorite ? "heart.fill" : "heart") }
            Button { sharing = true } label: { Image(systemName: "square.and.arrow.up") }
            Menu { Button("Edit", systemImage: "pencil") { editing = true }; Button("Delete", systemImage: "trash", role: .destructive) { confirmingDelete = true } } label: { Image(systemName: "ellipsis.circle") }
        }}
        .task { image = await MemoryPhotoStore.shared.thumbnail(named: memory.photoFilename, legacy: memory.photoData, maxPixels: 1800); attachments = MediaAttachmentCodec.decode(memory.mediaAttachmentsData); shareURLs = await withTaskGroup(of: URL.self) { group in attachments.forEach { value in group.addTask { await MediaAttachmentStore.shared.url(for: value) } }; var values: [URL] = []; for await url in group { values.append(url) }; return values } }
        .sheet(isPresented: $editing) { AddMemorySheet(baby: baby, memory: memory) }
        .sheet(isPresented: $sharing) { ActivityShareSheet(items: [shareText] + shareURLs + (image.map { [$0] } ?? [])) }
        .confirmationDialog("Delete this memory?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Memory", role: .destructive) { let file = memory.photoFilename; context.delete(memory); try? context.save(); Task { await MemoryPhotoStore.shared.delete(file) }; dismiss() }
        } message: { Text("This cannot be undone.") }
    }
}
