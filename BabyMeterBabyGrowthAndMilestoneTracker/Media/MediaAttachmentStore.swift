@preconcurrency import AVFoundation
import Foundation
import ImageIO
import UIKit

actor MediaAttachmentStore {
    static let shared = MediaAttachmentStore()
    private let fileManager = FileManager.default
    private var directory: URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MediaAttachments", isDirectory: true)
    }

    func importPhoto(_ data: Data, originalFilename: String? = nil) throws -> MediaAttachment {
        try prepareDirectory()
        guard let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.9) else {
            throw MediaAttachmentError.unreadablePhoto
        }
        let name = UUID().uuidString + ".jpg"
        try jpeg.write(to: directory.appendingPathComponent(name), options: .atomic)
        return MediaAttachment(kind: .photo, filename: name, originalFilename: originalFilename)
    }

    func importVideo(from source: URL, originalFilename: String? = nil) async throws -> MediaAttachment {
        try prepareDirectory()
        let name = UUID().uuidString + ".mov"
        let destination = directory.appendingPathComponent(name)
        try fileManager.copyItem(at: source, to: destination)
        do {
            let asset = AVURLAsset(url: destination)
            let duration = try await asset.load(.duration).seconds
            let thumbnailName = try await createPoster(for: asset)
            return MediaAttachment(kind: .video, filename: name, thumbnailFilename: thumbnailName,
                                   originalFilename: originalFilename, duration: duration.isFinite ? duration : nil)
        } catch {
            try? fileManager.removeItem(at: destination)
            throw MediaAttachmentError.unreadableVideo
        }
    }

    func url(for attachment: MediaAttachment) -> URL { directory.appendingPathComponent(attachment.filename) }

    func thumbnail(for attachment: MediaAttachment, maxPixels: CGFloat = 700) -> UIImage? {
        let name = attachment.thumbnailFilename ?? attachment.filename
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(name)),
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceThumbnailMaxPixelSize: maxPixels,
                       kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: image)
    }

    func delete(_ attachment: MediaAttachment) {
        try? fileManager.removeItem(at: directory.appendingPathComponent(attachment.filename))
        if let thumbnail = attachment.thumbnailFilename {
            try? fileManager.removeItem(at: directory.appendingPathComponent(thumbnail))
        }
    }

    private func prepareDirectory() throws { try fileManager.createDirectory(at: directory, withIntermediateDirectories: true) }

    private func createPoster(for asset: AVAsset) async throws -> String {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1200, height: 1200)
        let result = try await generator.image(at: CMTime(seconds: 0.1, preferredTimescale: 600)).image
        let name = UUID().uuidString + "-poster.jpg"
        guard let data = UIImage(cgImage: result).jpegData(compressionQuality: 0.82) else { throw MediaAttachmentError.unreadableVideo }
        try data.write(to: directory.appendingPathComponent(name), options: .atomic)
        return name
    }
}

enum MediaAttachmentError: LocalizedError {
    case unreadablePhoto, unreadableVideo
    var errorDescription: String? {
        switch self {
        case .unreadablePhoto: "This photo could not be added. Please try again."
        case .unreadableVideo: "This video could not be added. Please try again."
        }
    }
}
