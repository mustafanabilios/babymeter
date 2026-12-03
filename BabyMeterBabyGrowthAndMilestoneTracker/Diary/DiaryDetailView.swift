import SwiftUI
import SwiftData

struct DiaryDetailView: View {
    @Bindable var entry: DiaryEntry
    let baby: Baby
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var image: UIImage?
    @State private var attachments: [MediaAttachment] = []
    @State private var editing = false
    @State private var deleting = false
    @State private var sharing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(entry.date.formatted(date: .long, time: .omitted)).font(.subheadline).foregroundStyle(BMColor.textSecondary)
                if image != nil || !attachments.isEmpty {
                    BabyMeterMediaDisplay(mediaItems: attachments, fallbackImage: image)
                }
                if !entry.tags.isEmpty { Text(entry.tags.map { "#\($0)" }.joined(separator: "  ")).font(.subheadline).foregroundStyle(BMColor.coral) }
                Text(entry.body.isEmpty ? String(localized: "No story added.") : entry.body).font(.body).textSelection(.enabled)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
        }
        .background(BMColor.background).navigationTitle(entry.title).navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { entry.isFavorite.toggle(); entry.updatedAt = .now; try? context.save() } label: { Image(systemName: entry.isFavorite ? "heart.fill" : "heart") }.accessibilityLabel(entry.isFavorite ? "Remove from favorites" : "Add to favorites")
                Menu { Button("Edit", systemImage: "pencil") { editing = true }; Button("Share", systemImage: "square.and.arrow.up") { sharing = true }; Button("Delete", systemImage: "trash", role: .destructive) { deleting = true } } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .task {
            if let data = await DiaryPhotoStore.shared.data(named: entry.photoFilename) { image = UIImage(data: data) }
            attachments = MediaAttachmentCodec.decode(entry.mediaAttachmentsData)
        }
        .sheet(isPresented: $editing) { DiaryEditorView(baby: baby, entry: entry) }
        .sheet(isPresented: $sharing) { ActivityShareSheet(items: [entry.title, entry.body].filter { !$0.isEmpty } + (image.map { [$0] } ?? [])) }
        .confirmationDialog("Delete this diary entry?", isPresented: $deleting, titleVisibility: .visible) { Button("Delete Entry", role: .destructive) { delete() }; Button("Cancel", role: .cancel) {} } message: { Text("This memory and its diary photo will be removed. Other logs won’t be changed.") }
    }
    private func delete() { let filename = entry.photoFilename; try? DiaryStore.delete(entry, from: context); Task { await DiaryPhotoStore.shared.delete(filename) }; dismiss() }
}
