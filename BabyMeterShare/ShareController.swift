import AVFoundation
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The share sheet's entry point: copies what was shared out of the other app, one file at a time
/// (iOS gives an extension little memory), and shows `ShareSheetView`.
@objc(ShareController)
final class ShareController: UIViewController {
    private var folder = FileManager.default.temporaryDirectory.appendingPathComponent("share-" + UUID().uuidString, isDirectory: true)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(Palette.linen)
        let context = ShareBox.loadContext()
        if let language = context?.language { L10n.code = language }
        let draft = ShareDraft(context: context)
        let host = UIHostingController(rootView: ShareSheetView(draft: draft) { [weak self] _ in self?.finish() })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
            .filter { Self.type(of: $0) != nil }
        draft.tooMany = providers.count > ShareBox.maxItems
        let taken = Array(providers.prefix(ShareBox.maxItems))
        draft.arriving = taken.count
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let folder = folder
        Task { @MainActor in
            for (i, provider) in taken.enumerated() {
                let media = await Self.load(provider, into: folder, index: i)
                draft.arriving -= 1
                if let media { draft.add(media) }
            }
        }
    }

    private func finish() {
        try? FileManager.default.removeItem(at: folder)
        extensionContext?.completeRequest(returningItems: nil)
    }

    /// A photo when it is one (a Live Photo is both), otherwise a video.
    private static func type(of provider: NSItemProvider) -> UTType? {
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) { return .image }
        if provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) { return .movie }
        return nil
    }

    private static func load(_ provider: NSItemProvider, into folder: URL, index: Int) async -> SharedMedia? {
        guard let type = type(of: provider) else { return nil }
        var url = await file(provider, type, into: folder, index: index)
        if url == nil, type == .image { url = await drawn(provider, into: folder, index: index) }
        guard let url else { return nil }
        if type == .movie {
            let asset = AVURLAsset(url: url)
            let seconds = (try? await asset.load(.duration).seconds) ?? 0
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 900, height: 900)
            let frame = try? await generator.image(at: CMTime(seconds: min(0.3, seconds / 2), preferredTimescale: 600)).image
            return SharedMedia(url: url, isVideo: true, thumb: frame.map { UIImage(cgImage: $0) }, taken: await MediaDate.video(at: url), seconds: seconds.isFinite ? seconds : 0)
        }
        guard let thumb = thumbnail(url) else { return nil }
        return SharedMedia(url: url, isVideo: false, thumb: thumb, taken: MediaDate.photo(at: url))
    }

    /// The original file, copied before the other app takes it back.
    private static func file(_ provider: NSItemProvider, _ type: UTType, into folder: URL, index: Int) async -> URL? {
        await withCheckedContinuation { done in
            _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { source, _ in
                guard let source else { done.resume(returning: nil); return }
                let ext = source.pathExtension.isEmpty ? (type == .movie ? "mov" : "jpg") : source.pathExtension
                let copy = folder.appendingPathComponent("\(index).\(ext)")
                do {
                    try FileManager.default.copyItem(at: source, to: copy)
                    done.resume(returning: copy)
                } catch { done.resume(returning: nil) }
            }
        }
    }

    /// Some apps (and a fresh screenshot) hand over a picture in memory, with no file behind it.
    private static func drawn(_ provider: NSItemProvider, into folder: URL, index: Int) async -> URL? {
        guard provider.canLoadObject(ofClass: UIImage.self) else { return nil }
        return await withCheckedContinuation { done in
            _ = provider.loadObject(ofClass: UIImage.self) { object, _ in
                let url = folder.appendingPathComponent("\(index).jpg")
                guard let data = (object as? UIImage)?.jpegData(compressionQuality: 0.92), (try? data.write(to: url)) != nil else {
                    done.resume(returning: nil)
                    return
                }
                done.resume(returning: url)
            }
        }
    }

    private static func thumbnail(_ url: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 900, kCGImageSourceShouldCacheImmediately: true]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
    }
}
