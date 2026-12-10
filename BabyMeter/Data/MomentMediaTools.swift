import AVFoundation
import CoreData
import CoreTransferable
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// Photos and videos inside a moment, and the plumbing to show them.

enum MomentMediaKind: String {
    case photo, video
}

/// One thing to show in a moment's story: a photo or a video.
struct StoryItem: Identifiable {
    let id: String
    let kind: MomentMediaKind
    /// The photo itself, or a video's poster frame.
    let still: Data?
    let duration: Double
    /// Set for videos, to reach the movie data only when it's about to play.
    let media: MomentMedia?

    func image(maxSide: CGFloat) -> UIImage? {
        ImageTools.thumbnail(for: still, key: id, maxSide: maxSide)
    }
}

extension Moment {
    var mediaList: [MomentMedia] {
        ((media as? Set<MomentMedia>).map(Array.init) ?? []).sorted {
            $0.order != $1.order ? $0.order < $1.order : ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast)
        }
    }

    /// Everything to show, in the order the parent chose. Moments saved before
    /// multi-media support still show their single photo.
    var storyItems: [StoryItem] {
        let list = mediaList
        if list.isEmpty {
            guard photo != nil else { return [] }
            return [StoryItem(id: cacheKey + "-cover", kind: .photo, still: photo, duration: 0, media: nil)]
        }
        return list.map { m in
            let kind = MomentMediaKind(rawValue: m.kind ?? "") ?? .photo
            return StoryItem(id: m.cacheKey, kind: kind, still: kind == .video ? m.poster : m.data,
                             duration: m.duration, media: kind == .video ? m : nil)
        }
    }

    var hasVideo: Bool { mediaList.contains { $0.kind == MomentMediaKind.video.rawValue } }
    var mediaCount: Int { max(mediaList.count, photo == nil ? 0 : 1) }
}

// MARK: - Picking videos

/// A movie handed over by the photo picker, copied somewhere we can read it.
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}

enum VideoTools {
    /// Longest clip kept in a moment.
    static let maxSeconds: Double = 60

    struct Prepared {
        let data: Data
        let poster: Data?
        let duration: Double
    }

    enum Failure: Error { case export }

    /// Shrinks a picked video to 720p MP4 (first minute at most) and grabs a poster frame.
    static func prepare(url: URL) async throws -> Prepared {
        let asset = AVURLAsset(url: url)
        let full = try await asset.load(.duration).seconds
        let duration = min(full.isFinite ? full : 0, maxSeconds)

        let out = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1280x720) else { throw Failure.export }
        session.shouldOptimizeForNetworkUse = true
        if full > maxSeconds {
            session.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: maxSeconds, preferredTimescale: 600))
        }
        try await session.export(to: out, as: .mp4)
        let data = try Data(contentsOf: out)
        try? FileManager.default.removeItem(at: out)
        try? FileManager.default.removeItem(at: url)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1600, height: 1600)
        var poster: Data?
        do {
            let frame = try await generator.image(at: CMTime(seconds: min(0.3, duration / 2), preferredTimescale: 600)).image
            poster = UIImage(cgImage: frame).jpegData(compressionQuality: 0.85)
        } catch {
            poster = nil
        }
        return Prepared(data: data, poster: poster, duration: max(duration, 1))
    }
}

/// Videos are written to Caches once so AVPlayer can stream them from a file.
@MainActor
enum VideoCache {
    private static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MomentVideos", isDirectory: true)
    }

    static func url(for media: MomentMedia) async -> URL? {
        let name = (media.uuid?.uuidString ?? String(abs(media.cacheKey.hashValue))) + ".mp4"
        let target = folder.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: target.path) { return target }
        guard let data = media.data else { return nil }
        let dir = folder
        return await Task.detached(priority: .userInitiated) { () -> URL? in
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            do { try data.write(to: target, options: .atomic); return target } catch { return nil }
        }.value
    }
}

// MARK: - Playing video

/// A bare AVPlayer layer that fills its frame. Play, pause, mute and restart come from SwiftUI.
struct StoryVideoPlayer: UIViewRepresentable {
    let url: URL
    let playing: Bool
    let muted: Bool
    let restart: Int
    var loops = false

    func makeUIView(context: Context) -> PlayerContainer {
        let view = PlayerContainer()
        view.load(url)
        return view
    }

    func updateUIView(_ view: PlayerContainer, context: Context) {
        if view.url != url { view.load(url) }
        view.loops = loops
        view.player.isMuted = muted
        if context.coordinator.restart != restart {
            context.coordinator.restart = restart
            view.player.seek(to: .zero)
        }
        if playing { view.player.play() } else { view.player.pause() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(restart: restart) }

    static func dismantleUIView(_ view: PlayerContainer, coordinator: Coordinator) {
        view.player.pause()
        view.player.replaceCurrentItem(with: nil)
    }

    final class Coordinator {
        var restart: Int
        init(restart: Int) { self.restart = restart }
    }
}

final class PlayerContainer: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    let player = AVPlayer()
    private(set) var url: URL?
    var loops = false
    private var endObserver: NSObjectProtocol?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspectFill
        player.actionAtItemEnd = .pause
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    func load(_ url: URL) {
        self.url = url
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            guard let self, self.loops else { return }
            self.player.seek(to: .zero)
            self.player.play()
        }
    }
}
