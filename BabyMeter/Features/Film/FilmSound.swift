import AVFoundation
import CoreImage
import Foundation

// MARK: - The family's own clips

/// A few seconds of one saved video: its pictures, read forward as the film plays, and its sound.
final class FilmClip: @unchecked Sendable {
    let id: String
    private let asset: AVURLAsset
    private let composition: AVVideoComposition
    private let tracks: [AVAssetTrack]
    /// Where in the video the shot begins.
    private let from: Double
    private let length: Double
    private var reader: AVAssetReader?
    private var output: AVAssetReaderVideoCompositionOutput?
    private var last = -1.0
    private var current: CVPixelBuffer?
    private(set) var sound: [Float] = []

    private init(id: String, asset: AVURLAsset, composition: AVVideoComposition, tracks: [AVAssetTrack], from: Double, length: Double) {
        self.id = id
        self.asset = asset
        self.composition = composition
        self.tracks = tracks
        self.from = from
        self.length = length
    }

    static func open(id: String, url: URL, length: Double) async -> FilmClip? {
        let asset = AVURLAsset(url: url)
        guard let full = try? await asset.load(.duration).seconds, full > 0.3,
              let video = try? await asset.loadTracks(withMediaType: .video), !video.isEmpty,
              let composition = try? await AVMutableVideoComposition.videoComposition(withPropertiesOf: asset) else { return nil }
        composition.frameDuration = CMTime(value: 1, timescale: 30)
        // Skip the first shaky moment when there is enough to choose from.
        let from = max(0, min(full - length, full * 0.2))
        let clip = FilmClip(id: id, asset: asset, composition: composition, tracks: video, from: from, length: length)
        clip.sound = await clip.readSound()
        return clip
    }

    /// The picture at this many seconds into the shot. Called on the film's own queue, mostly moving forward.
    func frame(at t: Double) -> CIImage? {
        if reader == nil || t < last - 0.02 || t > last + 1.2 { restart(at: t) }
        while last < t - 1.0 / 60, let sample = output?.copyNextSampleBuffer() {
            if let buffer = CMSampleBufferGetImageBuffer(sample) { current = buffer }
            last = CMSampleBufferGetPresentationTimeStamp(sample).seconds - from
        }
        return current.map { CIImage(cvPixelBuffer: $0, options: [.colorSpace: NSNull()]) }
    }

    private func restart(at t: Double) {
        reader?.cancelReading()
        reader = nil
        output = nil
        guard let fresh = try? AVAssetReader(asset: asset) else { return }
        fresh.timeRange = CMTimeRange(start: CMTime(seconds: from + max(0, t), preferredTimescale: 600),
                                      duration: CMTime(seconds: max(0.2, length - t + 1), preferredTimescale: 600))
        let out = AVAssetReaderVideoCompositionOutput(videoTracks: tracks, videoSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferMetalCompatibilityKey as String: true])
        out.videoComposition = composition
        out.alwaysCopiesSampleData = false
        guard fresh.canAdd(out) else { return }
        fresh.add(out)
        guard fresh.startReading() else { return }
        reader = fresh
        output = out
        last = t - 1
    }

    /// 44.1 kHz stereo, interleaved.
    private func readSound() async -> [Float] {
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first, let reader = try? AVAssetReader(asset: asset) else { return [] }
        reader.timeRange = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 600), duration: CMTime(seconds: length, preferredTimescale: 600))
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
        guard reader.canAdd(output) else { return [] }
        reader.add(output)
        guard reader.startReading() else { return [] }
        var all: [Float] = []
        while let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            let bytes = CMBlockBufferGetDataLength(block)
            var part = [Float](repeating: 0, count: bytes / 4)
            CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: part.count * 4, destination: &part)
            all.append(contentsOf: part)
        }
        return all
    }
}

// MARK: - The mix

/// Lays the piece out bar by bar for this film: opening, as many sections as the cut needs, ending.
/// Each section rings on under the next one, so the joins can't be heard.
enum FilmSound {
    private static let rate = 44_100.0

    static func mix(_ plan: FilmPlan, clips: [String: FilmClip]) throws -> URL {
        let total = Int(plan.duration * rate)
        var left = [Float](repeating: 0, count: total), right = left

        if let url = Bundle.main.url(forResource: plan.track.file, withExtension: "m4a") {
            let file = try AVAudioFile(forReading: url)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else { throw CocoaError(.fileReadUnknown) }
            try file.read(into: buffer)
            if let data = buffer.floatChannelData {
                let l = data[0], r = file.processingFormat.channelCount > 1 ? data[1] : data[0]
                let count = Int(buffer.frameLength)
                // A click before the music marks sample 2205, whatever delay the decoder added.
                var peak = 2_205
                for i in 0..<min(9_000, count) where abs(l[i]) > abs(l[peak]) { peak = i }
                let shift = peak - 2_205
                var at = 0
                let ring = 132_300
                for name in ["I"] + plan.sections + ["O"] {
                    let part = plan.track.section(name)
                    let from = part.start + shift
                    let n = min(part.length + ring, count - from, total - at)
                    if n > 0 { for i in 0..<n { left[at + i] += l[from + i]; right[at + i] += r[from + i] } }
                    at += part.length
                }
            }
        }

        // Laughter and babble come through; the music steps back for them.
        for shot in plan.shots {
            guard let sound = clips[shot.pick.id]?.sound, sound.count > 4_000 else { continue }
            var energy: Float = 0, top: Float = 0.001
            for v in sound { energy += v * v; top = max(top, abs(v)) }
            guard (energy / Float(sound.count)).squareRoot() > 0.004 else { continue }
            let gain = min(4, 0.72 / top)
            let start = Int(shot.start * rate), n = min(sound.count / 2, Int(shot.length * rate), total - start)
            let edge = Int(0.22 * rate)
            for i in -edge..<(n + edge) {
                let j = start + i
                guard j >= 0, j < total else { continue }
                let inside = Float(Ease.smooth(Double(min(i + edge, n + edge - i)) / Double(edge * 2)))
                left[j] *= 1 - 0.62 * inside
                right[j] *= 1 - 0.62 * inside
                if i >= 0, i < n {
                    let k = Float(Ease.smooth(Double(min(i, n - i)) / Double(edge)))
                    left[j] += sound[i * 2] * gain * k
                    right[j] += sound[i * 2 + 1] * gain * k
                }
            }
        }

        let fade = Int(1.0 * rate)
        for i in 0..<min(fade, total) { let k = Float(Ease.smooth(Double(i) / Double(fade))); left[total - 1 - i] *= k; right[total - 1 - i] *= k }

        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 2, interleaved: false),
              let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total)), let data = out.floatChannelData else {
            throw CocoaError(.fileWriteUnknown)
        }
        out.frameLength = AVAudioFrameCount(total)
        for i in 0..<total { data[0][i] = max(-0.98, min(0.98, left[i])); data[1][i] = max(-0.98, min(0.98, right[i])) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("film-\(UUID().uuidString).caf")
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 16,
                                       AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false]
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        try file.write(from: out)
        return url
    }
}
