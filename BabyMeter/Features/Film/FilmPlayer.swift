import AVFoundation
import CoreData
import CoreImage
import Metal
import Observation
import QuartzCore
import SwiftUI
import UIKit

// MARK: - Renderer

/// Draws any second of the film. Always used from one queue at a time.
final class FilmRenderer {
    let plan: FilmPlan
    let canvas: FilmCanvas
    private let photos: FilmPhotos
    private let stage: FilmStage
    private let scene: FilmScene
    let context: CIContext
    let commands: MTLCommandQueue?

    init(plan: FilmPlan, clips: [String: FilmClip], pixelWidth: Int, keep: Int = 7) {
        self.plan = plan
        let device = MTLCreateSystemDefaultDevice()
        let queue = device?.makeCommandQueue()
        commands = queue
        // Plain sRGB numbers all the way: what is drawn is what is seen, and nothing is converted twice.
        let options: [CIContextOption: Any] = [.workingColorSpace: NSNull(), .outputColorSpace: NSNull(), .cacheIntermediates: false]
        let context = queue.map { CIContext(mtlCommandQueue: $0, options: options) } ?? CIContext(options: options)
        self.context = context
        canvas = FilmCanvas(pixelWidth: pixelWidth)
        photos = FilmPhotos(maxSide: max(500, min(2100, pixelWidth * 2)), keep: keep)
        stage = FilmStage(plan: plan, photos: photos, clips: clips, canvas: canvas) { image, rect in
            context.createCGImage(image, from: rect, format: .BGRA8, colorSpace: nil) ?? context.createCGImage(image, from: rect)
        }
        switch plan.style {
        case .cinema: scene = CinemaScene(stage)
        case .story: scene = StoryScene(stage)
        case .night: scene = NightScene(stage)
        case .joy: scene = JoyScene(stage)
        }
    }

    func image(at t: Double) -> CIImage {
        scene.draw(t)
        // The next photos are decoded on the side, before their cue.
        if let now = plan.shots.last(where: { $0.start <= t + 0.5 })?.index {
            photos.prepare(plan.shots[now..<min(now + 3, plan.shots.count)].map(\.pick))
        }
        return canvas.image.cropped(to: canvas.bounds)
    }

    func still(at t: Double) -> UIImage? {
        autoreleasepool {
            let frame = image(at: t)
            guard let cg = context.createCGImage(frame, from: canvas.bounds, format: .BGRA8, colorSpace: FilmArt.sRGB) else { return nil }
            return UIImage(cgImage: cg)
        }
    }

    func write(_ t: Double, to buffer: CVPixelBuffer) throws {
        let frame = image(at: t)
        let target = CIRenderDestination(pixelBuffer: buffer)
        target.colorSpace = nil
        try context.startTask(toRender: frame, from: canvas.bounds, to: target, at: .zero).waitUntilCompleted()
    }

    func show(_ t: Double, on layer: CAMetalLayer) {
        guard let commands, let drawable = layer.nextDrawable(), let buffer = commands.makeCommandBuffer() else { return }
        let frame = image(at: t)
        let target = CIRenderDestination(width: drawable.texture.width, height: drawable.texture.height, pixelFormat: layer.pixelFormat, commandBuffer: buffer) { drawable.texture }
        target.colorSpace = nil
        _ = try? context.startTask(toRender: frame, from: canvas.bounds, to: target, at: .zero)
        buffer.present(drawable)
        buffer.commit()
        // The type layers are reused for the next frame, so wait for this one to be drawn.
        buffer.waitUntilCompleted()
    }
}

// MARK: - Preparing

/// Everything around a plan that takes time to get ready: clips and the mixed sound.
struct FilmReel {
    let plan: FilmPlan
    let clips: [String: FilmClip]
    let sound: URL?

    @MainActor
    static func prepare(_ plan: FilmPlan, context: NSManagedObjectContext?) async -> FilmReel {
        var clips: [String: FilmClip] = [:]
        for shot in plan.shots {
            guard let id = shot.pick.clip, let media = try? context?.existingObject(with: id) as? MomentMedia,
                  let url = await VideoCache.url(for: media) else { continue }
            if Task.isCancelled { break }
            clips[shot.pick.id] = await FilmClip.open(id: shot.pick.id, url: url, length: shot.length)
        }
        let ready = clips
        let sound = await Task.detached(priority: .userInitiated) { try? FilmSound.mix(plan, clips: ready) }.value
        return FilmReel(plan: plan, clips: clips, sound: sound)
    }
}

// MARK: - Live preview

/// Plays the film live, so a change of template, music or words is on screen at once with nothing to export.
@MainActor
@Observable
final class FilmPlayer {
    private(set) var plan: FilmPlan?
    private(set) var isPlaying = false
    private(set) var isReady = false
    /// Coarse clock for the progress line.
    private(set) var progress = 0.0
    var ended = false

    @ObservationIgnored private var engine: FilmEngine?
    @ObservationIgnored private var audio: AVAudioPlayer?
    @ObservationIgnored private weak var view: FilmLayerView?
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var clock = 0.0
    @ObservationIgnored private var anchor = 0.0
    @ObservationIgnored private var sound: URL?
    @ObservationIgnored private var lastShown = 0.0
    /// Stops here and calls `onLimit` (the free taste of the film).
    @ObservationIgnored var limit: Double?
    @ObservationIgnored var onLimit: (() -> Void)?
    private(set) var reel: FilmReel?

    func attach(_ view: FilmLayerView) {
        self.view = view
        view.onSized = { [weak self] in self?.rebuild() }
        rebuild()
    }

    func load(_ plan: FilmPlan, context: NSManagedObjectContext?, autoplay: Bool) async {
        stopLink()
        audio?.stop()
        isReady = false
        isPlaying = false
        let made = await FilmReel.prepare(plan, context: context)
        guard !Task.isCancelled else { made.sound.map { try? FileManager.default.removeItem(at: $0) }; return }
        if let old = sound { try? FileManager.default.removeItem(at: old) }
        sound = made.sound
        reel = made
        self.plan = plan
        audio = made.sound.flatMap { try? AVAudioPlayer(contentsOf: $0) }
        audio?.prepareToPlay()
        clock = 0
        progress = 0
        ended = false
        rebuild()
        isReady = true
        if autoplay { play() }
    }

    private func rebuild() {
        guard let reel, let view, view.pixelWidth > 40 else { return }
        engine = FilmEngine(reel: reel, layer: view.metal, pixelWidth: view.pixelWidth)
        engine?.show(clock)
    }

    func play() {
        guard isReady, let plan, !isPlaying else { return }
        if ended || clock >= plan.duration - 0.1 { clock = 0; ended = false }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        audio?.currentTime = clock
        audio?.play()
        anchor = CACurrentMediaTime() - clock
        isPlaying = true
        UIApplication.shared.isIdleTimerDisabled = true
        startLink()
    }

    func pause() {
        guard isPlaying else { return }
        audio?.pause()
        isPlaying = false
        UIApplication.shared.isIdleTimerDisabled = false
        stopLink()
    }

    func toggle() { isPlaying ? pause() : play() }

    func seek(_ fraction: Double) {
        guard let plan else { return }
        clock = min(plan.duration - 0.05, max(0, fraction * plan.duration))
        progress = clock / plan.duration
        ended = false
        audio?.currentTime = clock
        anchor = CACurrentMediaTime() - clock
        if !isPlaying { engine?.show(clock) }
    }

    func close() {
        pause()
        audio = nil
        engine = nil
        if let sound { try? FileManager.default.removeItem(at: sound) }
        sound = nil
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
    }

    private func startLink() {
        stopLink()
        let link = CADisplayLink(target: Ticker { [weak self] in self?.tick() }, selector: #selector(Ticker.fire))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func stopLink() { link?.invalidate(); link = nil }

    private func tick() {
        guard let plan else { return }
        let now = CACurrentMediaTime()
        clock = now - anchor
        // Follow the sound if the two ever drift apart.
        if let audio, audio.isPlaying {
            let gap = audio.currentTime - clock
            if abs(gap) > 0.25 { anchor -= gap } else if abs(gap) > 0.03 { anchor -= gap * 0.05 }
        }
        if let limit, clock >= limit {
            pause()
            onLimit?()
            return
        }
        if clock >= plan.duration {
            clock = plan.duration
            pause()
            ended = true
            progress = 1
            return
        }
        engine?.show(clock)
        if now - lastShown > 0.1 { lastShown = now; progress = clock / plan.duration }
    }

    private final class Ticker: NSObject {
        let action: () -> Void
        init(_ action: @escaping () -> Void) { self.action = action }
        @objc func fire() { action() }
    }
}

/// Draws preview frames on its own queue. If a frame is late, the next one is simply skipped.
final class FilmEngine: @unchecked Sendable {
    private let queue = DispatchQueue(label: "babymeter.film.preview", qos: .userInteractive)
    private let layer: CAMetalLayer
    private var renderer: FilmRenderer?
    private let lock = NSLock()
    private var busy = false
    private var waiting: Double?

    init(reel: FilmReel, layer: CAMetalLayer, pixelWidth: Int) {
        self.layer = layer
        queue.async { [weak self] in self?.renderer = FilmRenderer(plan: reel.plan, clips: reel.clips, pixelWidth: pixelWidth) }
    }

    func show(_ t: Double) {
        lock.lock()
        if busy { waiting = t; lock.unlock(); return }
        busy = true
        lock.unlock()
        queue.async { [weak self] in self?.run(t) }
    }

    private func run(_ t: Double) {
        autoreleasepool { renderer?.show(t, on: layer) }
        lock.lock()
        let next = waiting
        waiting = nil
        busy = next != nil
        lock.unlock()
        if let next { queue.async { [weak self] in self?.run(next) } }
    }
}

final class FilmLayerView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var metal: CAMetalLayer { layer as! CAMetalLayer }
    var onSized: (() -> Void)?
    private(set) var pixelWidth = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        metal.device = MTLCreateSystemDefaultDevice()
        metal.pixelFormat = .bgra8Unorm
        metal.framebufferOnly = false
        metal.isOpaque = true
        metal.maximumDrawableCount = 3
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Sharp enough for a stage on the phone, light enough to play live on any of them.
        let wanted = min(810, Int(bounds.width * traitCollection.displayScale)) / 2 * 2
        guard wanted > 40, abs(wanted - pixelWidth) > 8 else { return }
        pixelWidth = wanted
        let canvas = FilmCanvas(pixelWidth: wanted)
        metal.drawableSize = canvas.bounds.size
        onSized?()
    }
}

struct FilmStageView: UIViewRepresentable {
    let player: FilmPlayer
    func makeUIView(context: Context) -> FilmLayerView {
        let view = FilmLayerView()
        player.attach(view)
        return view
    }
    func updateUIView(_ view: FilmLayerView, context: Context) {}
}

// MARK: - Export

/// Renders the film at 1080 × 1920 into an MP4 any phone and any app can play.
final class FilmExport: @unchecked Sendable {
    enum Failure: Error { case writer, cancelled }

    private let lock = NSLock()
    private var stopped = false
    func cancel() { lock.lock(); stopped = true; lock.unlock() }
    private var isStopped: Bool { lock.lock(); defer { lock.unlock() }; return stopped }

    func run(_ reel: FilmReel, name: String, pixelWidth: Int = 1080, progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let plan = reel.plan
        let sound: URL?
        if let s = reel.sound, FileManager.default.fileExists(atPath: s.path) { sound = s } else { sound = try? FilmSound.mix(plan, clips: reel.clips) }

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Film", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let safe = name.components(separatedBy: CharacterSet.alphanumerics.union(.whitespaces).inverted).joined()
        let url = folder.appendingPathComponent((safe.isEmpty ? "BabyMeter" : safe) + " BabyMeter.mp4")
        try? FileManager.default.removeItem(at: url)

        let renderer = FilmRenderer(plan: plan, clips: reel.clips, pixelWidth: pixelWidth, keep: 5)
        let size = renderer.canvas.bounds.size
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height),
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                                        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: Int(size.width * size.height * 5.2), AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                                              AVVideoMaxKeyFrameIntervalKey: 60, AVVideoExpectedSourceFrameRateKey: 30] as [String: Any]])
        video.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height), kCVPixelBufferMetalCompatibilityKey as String: true])
        guard writer.canAdd(video) else { throw Failure.writer }
        writer.add(video)

        var audioReader: AVAssetReader?
        var audioOutput: AVAssetReaderTrackOutput?
        var audioInput: AVAssetWriterInput?
        if let sound {
            let asset = AVURLAsset(url: sound)
            if let track = try? await asset.loadTracks(withMediaType: .audio).first, let reader = try? AVAssetReader(asset: asset) {
                let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                    AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
                let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                    AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000])
                input.expectsMediaDataInRealTime = false
                if reader.canAdd(output), writer.canAdd(input) {
                    reader.add(output)
                    writer.add(input)
                    if reader.startReading() { audioReader = reader; audioOutput = output; audioInput = input }
                }
            }
        }

        guard writer.startWriting() else { throw writer.error ?? Failure.writer }
        writer.startSession(atSourceTime: .zero)
        let frames = Int((plan.duration * 30).rounded())

        async let pictures: Int = Self.feed(video, "video") { [self] step in
            guard !isStopped, step < frames, writer.status == .writing, let pool = adaptor.pixelBufferPool else { return false }
            return autoreleasepool {
                var made: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
                guard let made else { return false }
                do { try renderer.write(Double(step) / 30, to: made) } catch { return false }
                if step % 9 == 0 { progress(Double(step) / Double(frames)) }
                return adaptor.append(made, withPresentationTime: CMTime(value: CMTimeValue(step), timescale: 30))
            }
        }
        let drawn: Int
        if let audioInput, let audioOutput {
            async let music: Int = Self.feed(audioInput, "audio") { [self] _ in
                guard !isStopped, let sample = audioOutput.copyNextSampleBuffer() else { return false }
                return audioInput.append(sample)
            }
            let (done, _) = await (pictures, music)
            drawn = done
        } else {
            drawn = await pictures
        }
        _ = audioReader
        if isStopped { writer.cancelWriting(); try? FileManager.default.removeItem(at: url); throw Failure.cancelled }
        // A film that stops half-way is not a film.
        guard drawn == frames, writer.status == .writing else { writer.cancelWriting(); throw writer.error ?? Failure.writer }
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(frames), timescale: 30))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure.writer }
        progress(1)
        return url
    }

    private final class Count: @unchecked Sendable { var step = 0; var finished = false }

    /// Hands the writer one piece at a time until `next` has nothing more.
    private static func feed(_ input: AVAssetWriterInput, _ label: String, _ next: @escaping (Int) -> Bool) async -> Int {
        let queue = DispatchQueue(label: "babymeter.film.export.\(label)", qos: .userInitiated)
        let count = Count()
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            input.requestMediaDataWhenReady(on: queue) {
                guard !count.finished else { return }
                while input.isReadyForMoreMediaData {
                    guard next(count.step) else {
                        count.finished = true
                        input.markAsFinished()
                        done.resume()
                        return
                    }
                    count.step += 1
                }
            }
        }
        return count.step
    }
}
