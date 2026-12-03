import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct MediaAttachmentPicker: View {
    @Binding var attachments: [MediaAttachment]
    @State private var selection: [PhotosPickerItem] = []
    @State private var isPreparing = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if attachments.isEmpty {
                Text("Add a photo or video to remember this moment.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                BabyMeterMediaDisplay(mediaItems: attachments, onRemove: remove)
            }
            PhotosPicker(selection: $selection, maxSelectionCount: 12, matching: .any(of: [.images, .videos])) {
                Label("Add media", systemImage: "photo.on.rectangle.angled")
                    .frame(minHeight: 44)
            }
            if isPreparing { Label("Preparing your media…", systemImage: "hourglass").foregroundStyle(.secondary) }
            if let errorMessage { Text(errorMessage).font(.footnote).foregroundStyle(.red) }
        }
        .onChange(of: selection) { _, items in
            guard !items.isEmpty else { return }
            Task { await importItems(items); selection = [] }
        }
    }

    @MainActor private func importItems(_ items: [PhotosPickerItem]) async {
        isPreparing = true; errorMessage = nil
        for item in items {
            do {
                if item.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                    guard let video = try await item.loadTransferable(type: SelectedVideo.self) else { throw MediaAttachmentError.unreadableVideo }
                    attachments.append(try await MediaAttachmentStore.shared.importVideo(from: video.url))
                } else {
                    guard let data = try await item.loadTransferable(type: Data.self) else { throw MediaAttachmentError.unreadablePhoto }
                    attachments.append(try await MediaAttachmentStore.shared.importPhoto(data))
                }
            } catch { errorMessage = (error as? LocalizedError)?.errorDescription ?? "This media could not be added. Please try again." }
        }
        isPreparing = false
    }

    private func remove(_ attachment: MediaAttachment) {
        attachments.removeAll { $0.id == attachment.id }
        Task { await MediaAttachmentStore.shared.delete(attachment) }
    }
}

private struct SelectedVideo: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { value in SentTransferredFile(value.url) } importing: { received in
            let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mov")
            try FileManager.default.copyItem(at: received.file, to: temporary)
            return Self(url: temporary)
        }
    }
}

