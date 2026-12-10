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
    /// Longest side of a stored video: 1080p, sharp on any iPhone screen.
    static let maxSide: CGFloat = 1920

    struct Prepared {
        let data: Data
        let poster: Data?
        let duration: Double
    }

    enum Failure: Error { case noVideo, reader, writer, export }

    /// Re-encodes a picked video as HEVC at a bitrate matched to its size and frame rate,
    /// which keeps it sharp at roughly a third of the size the camera saved — then grabs a
    /// poster frame. If the HEVC path fails for any reason, it falls back to a 720p export.
    static func prepare(url: URL) async throws -> Prepared {
        let asset = AVURLAsset(url: url)
        let full = try await asset.load(.duration).seconds
        let duration = min(full.isFinite ? full : 0, maxSeconds)

        let out: URL
        do {
            out = try await transcodeHEVC(asset: asset, seconds: duration)
        } catch {
            out = try await exportFallback(asset: asset, seconds: duration, fullLength: full)
        }
        let data = try Data(contentsOf: out)
        try? FileManager.default.removeItem(at: out)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1200, height: 1200)
        var poster: Data?
        do {
            let frame = try await generator.image(at: CMTime(seconds: min(0.3, duration / 2), preferredTimescale: 600)).image
            poster = ImageTools.compressed(frame, quality: 0.6)
        } catch {
            poster = nil
        }
        try? FileManager.default.removeItem(at: url)
        return Prepared(data: data, poster: poster, duration: max(duration, 1))
    }

    private static func temporaryMP4() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
    }

    /// AVAssetReader → AVAssetWriter, HEVC video + AAC audio.
    private static func transcodeHEVC(asset: AVURLAsset, seconds: Double) async throws -> URL {
        guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first else { throw Failure.noVideo }
        let audioTrack = try await asset.loadTracks(withMediaType: .audio).first
        let natural = try await videoTrack.load(.naturalSize)
        let transform = try await videoTrack.load(.preferredTransform)
        let fps = Double(try await videoTrack.load(.nominalFrameRate))

        // Keep the aspect ratio, cap the long side, use even dimensions.
        let longSide = max(abs(natural.width), abs(natural.height), 1)
        let scale = min(1, maxSide / longSide)
        let width = max(2, Int((abs(natural.width) * scale / 2).rounded()) * 2)
        let height = max(2, Int((abs(natural.height) * scale / 2).rounded()) * 2)
        // About 0.045 bits per pixel per frame suits HEVC for handheld video.
        let rate = fps > 1 ? min(fps, 60) : 30
        let bitrate = Int(min(max(Double(width * height) * rate * 0.045, 1_200_000), 3_400_000))

        let reader = try AVAssetReader(asset: asset)
        reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: seconds, preferredTimescale: 600))
        let videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        ])
        videoOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(videoOutput) else { throw Failure.reader }
        reader.add(videoOutput)

        let out = temporaryMP4()
        let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoScalingModeKey: AVVideoScalingModeResizeAspectFill,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: bitrate,
                AVVideoExpectedSourceFrameRateKey: Int(rate.rounded()),
                AVVideoMaxKeyFrameIntervalDurationKey: 2,
            ] as [String: Any],
        ])
        videoInput.transform = transform
        videoInput.expectsMediaDataInRealTime = false
        guard writer.canAdd(videoInput) else { throw Failure.writer }
        writer.add(videoInput)

        // Audio: added only when both sides accept it, so the reader never holds unread samples.
        var audioOutput: AVAssetReaderTrackOutput?
        var audioInput: AVAssetWriterInput?
        if let audioTrack {
            let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ])
            output.alwaysCopiesSampleData = false
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 96_000,
            ])
            input.expectsMediaDataInRealTime = false
            if reader.canAdd(output), writer.canAdd(input) {
                reader.add(output)
                writer.add(input)
                audioOutput = output
                audioInput = input
            }
        }

        guard reader.startReading() else { throw Failure.reader }
        guard writer.startWriting() else { reader.cancelReading(); throw Failure.writer }
        writer.startSession(atSourceTime: .zero)

        async let videoDone: Void = pump(output: videoOutput, into: videoInput, label: "video")
        if let audioOutput, let audioInput {
            async let audioDone: Void = pump(output: audioOutput, into: audioInput, label: "audio")
            _ = await (videoDone, audioDone)
        } else {
            await videoDone
        }

        if reader.status == .failed {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: out)
            throw Failure.reader
        }
        await writer.finishWriting()
        guard writer.status == .completed else {
            try? FileManager.default.removeItem(at: out)
            throw Failure.writer
        }
        return out
    }

    /// Moves samples from the reader to the writer until the track ends.
    private static func pump(output: AVAssetReaderOutput, into input: AVAssetWriterInput, label: String) async {
        let queue = DispatchQueue(label: "babymeter.transcode.\(label)")
        let state = PumpState()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            input.requestMediaDataWhenReady(on: queue) {
                guard !state.finished else { return }
                while input.isReadyForMoreMediaData {
                    guard let buffer = output.copyNextSampleBuffer(), input.append(buffer) else {
                        state.finished = true
                        input.markAsFinished()
                        continuation.resume()
                        return
                    }
                }
            }
        }
    }

    /// Only touched on the pump's own serial queue.
    private final class PumpState: @unchecked Sendable {
        var finished = false
    }

    /// The simpler path: Apple's 720p export preset.
    private static func exportFallback(asset: AVURLAsset, seconds: Double, fullLength: Double) async throws -> URL {
        let out = temporaryMP4()
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1280x720) else { throw Failure.export }
        session.shouldOptimizeForNetworkUse = true
        if fullLength > seconds {
            session.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: seconds, preferredTimescale: 600))
        }
        try await session.export(to: out, as: .mp4)
        return out
    }
}

/// Videos are written to Caches once so AVPlayer can stream them from a file.
@MainActor
enum VideoCache {
    private static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MomentVideos", isDirectory: true)
    }

    /// Playback copies live in Caches. Old ones are cleared so videos aren't stored twice for long.
    private static var trimmed = false

    static func url(for media: MomentMedia) async -> URL? {
        if !trimmed {
            trimmed = true
            let dir = folder
            Task.detached(priority: .background) { trim(dir) }
        }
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

    /// Drops copies not played for a few days, then the oldest until under the size cap.
    nonisolated private static func trim(_ dir: URL) {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.contentModificationDateKey, .contentAccessDateKey, .fileSizeKey]
        guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys) else { return }
        var entries: [(url: URL, used: Date, size: Int)] = files.compactMap { url in
            guard let v = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            let used = max(v.contentAccessDate ?? .distantPast, v.contentModificationDate ?? .distantPast)
            return (url, used, v.fileSize ?? 0)
        }
        let keepDays: Double = 5
        let maxBytes = 400 * 1024 * 1024
        let cutoff = Date().addingTimeInterval(-keepDays * 86_400)
        for entry in entries where entry.used < cutoff { try? fm.removeItem(at: entry.url) }
        entries = entries.filter { $0.used >= cutoff }.sorted { $0.used < $1.used }
        var total = entries.reduce(0) { $0 + $1.size }
        for entry in entries where total > maxBytes {
            try? fm.removeItem(at: entry.url)
            total -= entry.size
        }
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
