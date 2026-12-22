import CoreImage
import CoreImage.CIFilterBuiltins
import CoreVideo
import ImageIO
import SwiftUI
import UIKit
import Vision

// The drawing tools for one frame. Scenes work on a 1080 × 1920 page with the origin at the top left;
// the canvas turns that into pixels at whatever size the preview or the export needs.

// MARK: - Easing

enum Ease {
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func smooth(_ x: Double) -> Double { let v = clamp(x); return v * v * (3 - 2 * v) }
    static func out(_ x: Double) -> Double { let v = 1 - clamp(x); return 1 - v * v * v }
    static func into(_ x: Double) -> Double { let v = clamp(x); return v * v * v }
    static func inOut(_ x: Double) -> Double {
        let v = clamp(x)
        if v < 0.5 { return 4 * v * v * v }
        let u = -2 * v + 2
        return 1 - u * u * u / 2
    }
    /// 0 → 1 with a natural overshoot, by seconds since it was let go.
    static func spring(_ t: Double, response: Double = 0.45, damping: Double = 0.62) -> Double {
        guard t > 0 else { return 0 }
        let w0 = 2 * Double.pi / response
        let wd = w0 * (1 - damping * damping).squareRoot()
        return 1 - exp(-damping * w0 * t) * (cos(wd * t) + damping * w0 / wd * sin(wd * t))
    }
    /// 0 → 1 → 0 around the middle.
    static func bump(_ x: Double, _ width: Double) -> Double { exp(-(x / width) * (x / width)) }
}

/// Repeatable randomness: the same film every time.
struct FilmDice {
    private var rng: PosterRandom
    init(_ seed: Int) { rng = PosterRandom(state: UInt64(truncatingIfNeeded: seed &* 2_654_435_761 &+ 12_345)) }
    mutating func roll(_ a: Double, _ b: Double) -> Double { a + (b - a) * Double(rng.next() >> 11) / Double(UInt64(1) << 53) }
    mutating func pick(_ n: Int) -> Int { Int(rng.next() % UInt64(max(1, n))) }
}

// MARK: - Photos

struct FilmPhoto {
    let image: CIImage
    let size: CGSize
    /// Where the baby is, 0…1 from the top left.
    let focus: CGPoint
    /// The box around every face, when there are any.
    var faces: CGRect?
    var aspect: CGFloat { size.width / max(size.height, 1) }
}

/// Decodes photos just before they are needed and lets go of them after.
final class FilmPhotos: @unchecked Sendable {
    private let maxSide: Int
    private let lock = NSLock()
    private var ready: [String: FilmPhoto] = [:]
    private var order: [String] = []
    private var loading: Set<String> = []
    private let queue = DispatchQueue(label: "babymeter.film.photos", qos: .userInitiated)
    private static let focusCache = NSCache<NSString, NSValue>()
    private let keep: Int

    init(maxSide: Int, keep: Int = 8) { self.maxSide = maxSide; self.keep = keep }

    func photo(_ pick: FilmPick) -> FilmPhoto? {
        lock.lock()
        if let hit = ready[pick.id] {
            order.removeAll { $0 == pick.id }
            order.append(pick.id)
            lock.unlock()
            return hit
        }
        lock.unlock()
        guard let made = decode(pick) else { return nil }
        store(made, pick.id)
        return made
    }

    func prepare(_ picks: [FilmPick]) {
        for pick in picks {
            lock.lock()
            let skip = ready[pick.id] != nil || loading.contains(pick.id)
            if !skip { loading.insert(pick.id) }
            lock.unlock()
            guard !skip else { continue }
            queue.async { [weak self] in
                guard let self else { return }
                if let made = self.decode(pick) { self.store(made, pick.id) }
                self.lock.lock()
                self.loading.remove(pick.id)
                self.lock.unlock()
            }
        }
    }

    private var aspects: [String: CGFloat] = [:]

    /// Width over height, read from the file's header without decoding the photo.
    func aspect(_ pick: FilmPick) -> CGFloat {
        lock.lock()
        defer { lock.unlock() }
        if let hit = aspects[pick.id] { return hit }
        var value: CGFloat = 0.75
        if let data = pick.still, let source = CGImageSourceCreateWithData(data as CFData, nil),
           let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let w = info[kCGImagePropertyPixelWidth] as? Double, let h = info[kCGImagePropertyPixelHeight] as? Double, w > 0, h > 0 {
            let turned = (info[kCGImagePropertyOrientation] as? UInt32 ?? 1) >= 5
            value = CGFloat(turned ? h / w : w / h)
        }
        aspects[pick.id] = value
        return value
    }

    private func store(_ photo: FilmPhoto, _ id: String) {
        lock.lock()
        ready[id] = photo
        order.removeAll { $0 == id }
        order.append(id)
        while order.count > keep { ready[order.removeFirst()] = nil }
        lock.unlock()
    }

    private func decode(_ pick: FilmPick) -> FilmPhoto? {
        autoreleasepool {
            guard let data = pick.still, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxSide,
            ]
            guard let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary), let flat = FilmArt.flatten(thumb) else { return nil }
            let key = "\(pick.id)-\(data.count)" as NSString
            let faces: CGRect
            if let hit = Self.focusCache.object(forKey: key) {
                faces = hit.cgRectValue
            } else {
                faces = Self.findFaces(in: flat)
                Self.focusCache.setObject(NSValue(cgRect: faces), forKey: key)
            }
            // A little above the centre when there is no face to look at.
            let focus = faces.isEmpty ? CGPoint(x: 0.5, y: 0.44) : CGPoint(x: faces.midX, y: faces.midY)
            return FilmPhoto(image: CIImage(cgImage: flat, options: [.colorSpace: NSNull()]),
                             size: CGSize(width: flat.width, height: flat.height), focus: focus, faces: faces.isEmpty ? nil : faces)
        }
    }

    private static func findFaces(in image: CGImage) -> CGRect {
        let request = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let faces = (request.results ?? []).map(\.boundingBox).filter { $0.width > 0.03 }
        guard let first = faces.first else { return .zero }
        let all = faces.reduce(first) { $0.union($1) }
        return CGRect(x: all.minX, y: 1 - all.maxY, width: all.width, height: all.height)
    }
}

// MARK: - Baked pictures

/// Textures made once: light, paper, grain, ink. Everything is plain sRGB numbers, no colour management.
enum FilmArt {
    static func ci(_ image: CGImage) -> CIImage { CIImage(cgImage: image, options: [.colorSpace: NSNull()]) }

    static let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    static func context(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    }

    /// Any photo as 8-bit sRGB, so wide-colour and grey photos all behave the same.
    static func flatten(_ image: CGImage) -> CGImage? {
        guard let ctx = context(image.width, image.height) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return ctx.makeImage()
    }

    /// Draws with UIKit's top-left origin at one pixel per point.
    static func bake(_ size: CGSize, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }
    }

    static func baked(_ size: CGSize, _ draw: (CGContext) -> Void) -> CIImage {
        guard let cg = bake(size, draw).cgImage else { return CIImage.empty() }
        return ci(cg)
    }

    private static func radial(_ ctx: CGContext, _ size: CGFloat, _ stops: [(UIColor, CGFloat)]) {
        let g = CGGradient(colorsSpace: sRGB, colors: stops.map { $0.0.cgColor } as CFArray, locations: stops.map(\.1))
        if let g {
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: size / 2, y: size / 2), startRadius: 0,
                                   endCenter: CGPoint(x: size / 2, y: size / 2), endRadius: size / 2, options: [])
        }
    }

    /// A soft round light.
    static func glow(_ hex: UInt32, _ strength: CGFloat = 1) -> UIImage {
        let c = UIColor(hex: hex)
        return bake(CGSize(width: 256, height: 256)) { ctx in
            radial(ctx, 256, [(c.withAlphaComponent(strength), 0), (c.withAlphaComponent(strength * 0.42), 0.3),
                              (c.withAlphaComponent(strength * 0.1), 0.65), (c.withAlphaComponent(0), 1)])
        }
    }

    static let whiteGlow = glow(0xFFFFFF)
    static let warmGlow = glow(0xFFC27A)

    /// A blurred rounded rectangle for shadows, stretched to size.
    static let shadow: CIImage = baked(CGSize(width: 300, height: 380)) { ctx in
        ctx.setShadow(offset: .zero, blur: 46, color: UIColor.black.withAlphaComponent(1).cgColor)
        ctx.setFillColor(UIColor.black.cgColor)
        ctx.addPath(UIBezierPath(roundedRect: CGRect(x: 50, y: 50, width: 200, height: 280), cornerRadius: 22).cgPath)
        ctx.fillPath()
    }

    // MARK: Noise

    static func noise(_ x: Double, _ y: Double, _ seed: Int, wrap: Int = 0) -> Double {
        func h(_ i: Int, _ j: Int) -> Double {
            let a = wrap > 0 ? ((i % wrap) + wrap) % wrap : i
            let b = wrap > 0 ? ((j % wrap) + wrap) % wrap : j
            var n = UInt64(truncatingIfNeeded: a &* 374_761_393 &+ b &* 668_265_263 &+ seed &* 982_451_653)
            n = (n ^ (n >> 13)) &* 1_274_126_177
            return Double((n ^ (n >> 16)) & 0xFFFF) / 65535
        }
        let xi = Int(floor(x)), yi = Int(floor(y))
        let u = Ease.smooth(x - Double(xi)), v = Ease.smooth(y - Double(yi))
        let top = h(xi, yi) * (1 - u) + h(xi + 1, yi) * u
        let low = h(xi, yi + 1) * (1 - u) + h(xi + 1, yi + 1) * u
        return top * (1 - v) + low * v
    }

    static func clouds(_ x: Double, _ y: Double, _ seed: Int) -> Double {
        noise(x, y, seed) * 0.5 + noise(x * 2, y * 2, seed + 1) * 0.27 + noise(x * 4, y * 4, seed + 2) * 0.15 + noise(x * 9, y * 9, seed + 3) * 0.08
    }

    static func grey(_ w: Int, _ h: Int, _ value: (Int, Int) -> Double) -> CIImage {
        var bytes = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h { for x in 0..<w { bytes[y * w + x] = UInt8(max(0, min(255, value(x, y) * 255))) } }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: provider, decode: nil,
                                  shouldInterpolate: true, intent: .defaultIntent) else { return CIImage.empty() }
        return ci(image)
    }

    /// When wet paint reaches each point of the paper: 0 first, 1 never. The edge is ragged like a real wash.
    static func ink(_ w: Int, _ h: Int, seed: Int, ragged: Double) -> CIImage {
        grey(w, h) { x, y in
            let u = Double(x) / Double(w), v = Double(y) / Double(h)
            let edge = min(Double(min(x, w - 1 - x)), Double(min(y, h - 1 - y))) / Double(min(w, h))
            let rough = (clouds(u * 7, v * 7 * Double(h) / Double(w), seed) - 0.5) * ragged
            if edge + rough < ragged * 0.36 { return 1 }
            let dx = u - 0.5, dy = v - 0.5
            let far = (dx * dx + dy * dy).squareRoot() / 0.72
            return min(0.86, far * 0.52 + clouds(u * 3.2, v * 4.2, seed + 9) * 0.5 - 0.08)
        }
    }

    static let inkMaps: [CIImage] = (0..<3).map { ink(210, 270, seed: 11 + $0 * 17, ragged: 0.075) }
    static let blotMaps: [CIImage] = (0..<3).map { ink(210, 270, seed: 71 + $0 * 23, ragged: 0.34) }

    /// Fine film grain around mid grey.
    static let grain: CIImage = {
        var dice = FilmDice(7)
        return grey(540, 960) { _, _ in 0.5 + (dice.roll(-1, 1) + dice.roll(-1, 1)) * 0.075 }
    }()

    /// Watercolour paper that repeats without a seam.
    static let paper: CIImage = {
        let w = 540, h = 960
        var dice = FilmDice(3)
        guard let ctx = context(w, h), let base = ctx.data else { return CIImage.empty() }
        let row = ctx.bytesPerRow
        let p = base.bindMemory(to: UInt8.self, capacity: row * h)
        for y in 0..<h {
            for x in 0..<w {
                // Noise cells of 60 px wrap at 9 × 16 cells.
                let n = noiseTile(Double(x) / 60, Double(y) / 60)
                let v = (n - 0.5) * 2.4 + dice.roll(-3.2, 3.2)
                let i = y * row + x * 4
                p[i] = UInt8(max(0, min(255, 236 + v * 1.25)))
                p[i + 1] = UInt8(max(0, min(255, 245 + v)))
                p[i + 2] = UInt8(max(0, min(255, 251 + v * 0.8)))
                p[i + 3] = 255
            }
        }
        return ctx.makeImage().map(ci) ?? CIImage.empty()
    }()

    /// White that melts away at the top and bottom, for a wide photo laid over its own blur.
    static let feather: CIImage = baked(CGSize(width: 16, height: 400)) { ctx in
        let g = CGGradient(colorsSpace: sRGB, colors: [UIColor.white.withAlphaComponent(0).cgColor, UIColor.white.cgColor, UIColor.white.cgColor,
                                                       UIColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 0.18, 0.82, 1])
        if let g { ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 400), options: []) }
    }

    private static func noiseTile(_ x: Double, _ y: Double) -> Double {
        func h(_ i: Int, _ j: Int) -> Double {
            var n = UInt64(truncatingIfNeeded: (i % 9) &* 374_761_393 &+ (j % 16) &* 668_265_263 &+ 99_991)
            n = (n ^ (n >> 13)) &* 1_274_126_177
            return Double((n ^ (n >> 16)) & 0xFFFF) / 65535
        }
        let xi = Int(x), yi = Int(y)
        let u = Ease.smooth(x - Double(xi)), v = Ease.smooth(y - Double(yi))
        return (h(xi, yi) * (1 - u) + h(xi + 1, yi) * u) * (1 - v) + (h(xi, yi + 1) * (1 - u) + h(xi + 1, yi + 1) * u) * v
    }

    /// Darkens the edges and the foot of a full-screen photo so words stay readable.
    static let vignette: CIImage = baked(CGSize(width: 540, height: 960)) { ctx in
        let edge = CGGradient(colorsSpace: sRGB, colors: [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0).cgColor,
                                                          UIColor.black.withAlphaComponent(0.5).cgColor] as CFArray, locations: [0, 0.55, 1])
        if let edge {
            ctx.drawRadialGradient(edge, startCenter: CGPoint(x: 270, y: 440), startRadius: 0, endCenter: CGPoint(x: 270, y: 440), endRadius: 720, options: [.drawsAfterEndLocation])
        }
        let foot = CGGradient(colorsSpace: sRGB, colors: [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0.62).cgColor] as CFArray, locations: [0, 1])
        if let foot { ctx.drawLinearGradient(foot, start: CGPoint(x: 0, y: 560), end: CGPoint(x: 0, y: 960), options: [.drawsAfterEndLocation]) }
    }

    /// The night sky, from the horizon's last light to deep blue.
    static let sky: CIImage = baked(CGSize(width: 54, height: 960)) { ctx in
        let g = CGGradient(colorsSpace: sRGB, colors: [UIColor(hex: 0x0B1030).cgColor, UIColor(hex: 0x182150).cgColor, UIColor(hex: 0x2F3576).cgColor,
                                                       UIColor(hex: 0x594E93).cgColor] as CFArray, locations: [0, 0.42, 0.78, 1])
        if let g { ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 960), options: []) }
    }
}

extension CIImage {
    func faded(_ a: Double) -> CIImage {
        a >= 0.998 ? self : applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(max(0, a)))])
    }

    /// Keeps only what is inside the mask's alpha.
    func inside(_ mask: CIImage) -> CIImage { applyingFilter("CISourceInCompositing", parameters: [kCIInputBackgroundImageKey: mask]) }

    /// Adds light, like a second exposure on film.
    func screened(on back: CIImage) -> CIImage { applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: back]) }
}

// MARK: - Type

/// Words set once and then moved one by one.
struct FilmText {
    struct Word {
        let image: UIImage
        /// Relative to the block: x from the anchor (centre, or the leading edge), y from the top.
        let frame: CGRect
        let line: Int
    }
    let words: [Word]
    let size: CGSize
    let point: CGFloat
}

enum FilmFont {
    static func round(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> UIFont {
        UIFont(name: StoryFont.name(for: weight), size: size) ?? .systemFont(ofSize: size, weight: .semibold)
    }

    /// The film-title face: New York for Latin, Damascus for Arabic.
    static func title(_ size: CGFloat, for text: String, bold: Bool = false) -> UIFont {
        if FilmType.isArabic(text) {
            return UIFont(name: bold ? "DamascusSemiBold" : "DamascusMedium", size: size * 1.06) ?? round(size, .medium)
        }
        let base = UIFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
        return base.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? base
    }
}

final class FilmType {
    private var cache: [String: FilmText] = [:]
    private let scale: CGFloat
    init(scale: CGFloat) { self.scale = scale }

    static func isArabic(_ s: String) -> Bool { s.unicodeScalars.contains { (0x0590...0x08FF).contains($0.value) || (0xFB50...0xFEFC).contains($0.value) } }

    func set(_ string: String, font: UIFont, color: UIColor, width: CGFloat, kern: CGFloat = 0, leading: Bool = false,
             shadow: UIColor? = nil, lines maxLines: Int = 3, spacing: CGFloat = 1.0) -> FilmText {
        let key = "\(string)|\(font.fontName)|\(font.pointSize)|\(color.hash)|\(width)|\(kern)|\(leading)|\(shadow?.hash ?? 0)|\(maxLines)"
        if let hit = cache[key] { return hit }
        var size = font.pointSize
        var made = layout(string, font: font, color: color, width: width, kern: kern, leading: leading, shadow: shadow, spacing: spacing)
        while (made.words.last?.line ?? 0) >= maxLines || made.size.width > width + 1, size > font.pointSize * 0.4 {
            size *= 0.92
            made = layout(string, font: font.withSize(size), color: color, width: width, kern: kern * size / font.pointSize, leading: leading,
                          shadow: shadow, spacing: spacing)
        }
        cache[key] = made
        return made
    }

    private func layout(_ string: String, font: UIFont, color: UIColor, width: CGFloat, kern: CGFloat, leading: Bool,
                        shadow: UIColor?, spacing: CGFloat) -> FilmText {
        let rtl = Self.isArabic(string)
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        if kern != 0, !rtl { attributes[.kern] = kern }
        let space = (" " as NSString).size(withAttributes: attributes).width + (rtl ? 0 : kern)
        let parts = string.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
        let set: [NSAttributedString] = parts.map { part in
            let made = NSMutableAttributedString(string: part, attributes: attributes)
            guard rtl, font.familyName.hasPrefix("Damascus") else { return made }
            // Damascus has no numerals; New York's sit well beside it.
            let numerals = FilmFont.title(font.pointSize * 0.86, for: "0")
            for (i, ch) in part.utf16.enumerated() where (48...57).contains(ch) { made.addAttribute(.font, value: numerals, range: NSRange(location: i, length: 1)) }
            return made
        }
        let sizes = set.map { $0.size() }
        var rows: [[Int]] = [[]]
        var x: CGFloat = 0
        for i in parts.indices {
            let w = sizes[i].width
            if !rows[rows.count - 1].isEmpty, x + space + w > width { rows.append([]); x = 0 }
            x += (rows[rows.count - 1].isEmpty ? 0 : space) + w
            rows[rows.count - 1].append(i)
        }
        let lineHeight = font.lineHeight * spacing
        let pad = font.pointSize * 0.4
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(0.5, scale)
        format.opaque = false
        format.preferredRange = .standard
        var words: [FilmText.Word] = []
        var widest: CGFloat = 0
        for (r, row) in rows.enumerated() {
            let total = row.reduce(0) { $0 + sizes[$1].width } + space * CGFloat(max(0, row.count - 1))
            widest = max(widest, total)
            // Measured from the reading edge, then mirrored for Arabic.
            var along: CGFloat = 0
            for i in row {
                let w = sizes[i].width, h = sizes[i].height
                let fromEdge = leading ? along : along - total / 2
                let left = rtl ? -(fromEdge + w) : fromEdge
                let image = UIGraphicsImageRenderer(size: CGSize(width: ceil(w + pad * 2), height: ceil(h + pad * 2)), format: format).image { ctx in
                    if let shadow { ctx.cgContext.setShadow(offset: .zero, blur: font.pointSize * 0.28 * max(0.5, scale), color: shadow.cgColor) }
                    set[i].draw(at: CGPoint(x: pad, y: pad))
                }
                words.append(.init(image: image, frame: CGRect(x: left - pad, y: CGFloat(r) * lineHeight - pad, width: image.size.width, height: image.size.height), line: r))
                along += w + space
            }
        }
        return FilmText(words: words, size: CGSize(width: widest, height: CGFloat(rows.count) * lineHeight), point: font.pointSize)
    }
}

enum FilmMove { case rise, pop, focus }

// MARK: - Line art

/// A drawing as points, so it can be drawn stroke by stroke.
struct FilmLine {
    let strokes: [[CGPoint]]
    let count: Int

    init(_ strokes: [[CGPoint]]) { self.strokes = strokes; count = strokes.reduce(0) { $0 + $1.count } }

    init(_ path: CGPath, steps: Int = 14) {
        let pen = Pen(steps: steps)
        path.applyWithBlock { pen.take($0.pointee) }
        self.init(pen.out)
    }

    /// Turns a path's curves into points.
    private final class Pen {
        var out: [[CGPoint]] = []
        private var now = CGPoint.zero, first = CGPoint.zero
        private let steps: Int
        init(steps: Int) { self.steps = steps }

        private func add(_ p: CGPoint) {
            if out.isEmpty { out.append([]) }
            out[out.count - 1].append(p)
        }

        private func mix(_ points: [CGPoint], _ weights: [CGFloat]) -> CGPoint {
            var x: CGFloat = 0, y: CGFloat = 0
            for i in points.indices { x += points[i].x * weights[i]; y += points[i].y * weights[i] }
            return CGPoint(x: x, y: y)
        }

        func take(_ e: CGPathElement) {
            let p = e.points
            switch e.type {
            case .moveToPoint:
                now = p[0]
                first = now
                out.append([now])
            case .addLineToPoint:
                line(to: p[0])
            case .addQuadCurveToPoint:
                let set = [now, p[0], p[1]]
                for i in 1...steps {
                    let k = CGFloat(i) / CGFloat(steps), m = 1 - k
                    let w: [CGFloat] = [m * m, 2 * m * k, k * k]
                    add(mix(set, w))
                }
                now = p[1]
            case .addCurveToPoint:
                let set = [now, p[0], p[1], p[2]]
                for i in 1...steps {
                    let k = CGFloat(i) / CGFloat(steps), m = 1 - k
                    let a: CGFloat = m * m * m, b: CGFloat = 3 * m * m * k
                    let c: CGFloat = 3 * m * k * k, d: CGFloat = k * k * k
                    add(mix(set, [a, b, c, d]))
                }
                now = p[2]
            case .closeSubpath:
                line(to: first)
            @unknown default:
                break
            }
        }

        private func line(to end: CGPoint) {
            for i in 1...6 {
                let k = CGFloat(i) / 6
                add(mix([now, end], [1 - k, k]))
            }
            now = end
        }
    }

    /// Strokes the first `progress` of the drawing and returns where the pen is.
    @discardableResult
    func stroke(_ ctx: CGContext, _ progress: Double, color: UIColor, width: CGFloat, map: (CGPoint) -> CGPoint = { $0 }) -> CGPoint? {
        guard progress > 0, count > 1 else { return nil }
        var left = max(1, Int((Double(count) * min(1, progress)).rounded()))
        var tip: CGPoint?
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for s in strokes where left > 0 {
            let n = min(left, s.count)
            left -= n
            guard n > 1 else { continue }
            let pts = s.prefix(n).map(map)
            ctx.beginPath()
            ctx.addLines(between: pts)
            ctx.strokePath()
            tip = pts.last
        }
        return tip
    }
}

enum FilmDoodle {
    /// Drawings on a 100 × 100 square.
    static let heart: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 50, y: 30))
        p.addCurve(to: CGPoint(x: 8, y: 36), control1: CGPoint(x: 42, y: 8), control2: CGPoint(x: 10, y: 8))
        p.addCurve(to: CGPoint(x: 50, y: 88), control1: CGPoint(x: 6, y: 60), control2: CGPoint(x: 32, y: 74))
        p.addCurve(to: CGPoint(x: 92, y: 36), control1: CGPoint(x: 68, y: 74), control2: CGPoint(x: 94, y: 60))
        p.addCurve(to: CGPoint(x: 50, y: 30), control1: CGPoint(x: 90, y: 8), control2: CGPoint(x: 58, y: 8))
        return p
    }()

    static let star: CGPath = {
        let p = CGMutablePath()
        for i in 0..<10 {
            let a = -Double.pi / 2 + Double(i) * .pi / 5, r = i % 2 == 0 ? 46.0 : 20.0
            let q = CGPoint(x: 50 + cos(a) * r, y: 50 + sin(a) * r)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }()

    static let cloud: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 22, y: 72))
        p.addCurve(to: CGPoint(x: 24, y: 44), control1: CGPoint(x: 2, y: 70), control2: CGPoint(x: 4, y: 42))
        p.addCurve(to: CGPoint(x: 60, y: 34), control1: CGPoint(x: 26, y: 18), control2: CGPoint(x: 54, y: 14))
        p.addCurve(to: CGPoint(x: 80, y: 72), control1: CGPoint(x: 92, y: 26), control2: CGPoint(x: 104, y: 70))
        p.closeSubpath()
        return p
    }()

    static let leaf: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 50, y: 96))
        p.addCurve(to: CGPoint(x: 52, y: 10), control1: CGPoint(x: 44, y: 66), control2: CGPoint(x: 60, y: 40))
        for (i, y) in [70.0, 50.0, 30.0].enumerated() {
            let r = 26.0 - Double(i) * 5
            p.move(to: CGPoint(x: 50, y: y))
            p.addQuadCurve(to: CGPoint(x: 50 - r, y: y - r * 0.8), control: CGPoint(x: 50 - r, y: y + 4))
            p.addQuadCurve(to: CGPoint(x: 50, y: y), control: CGPoint(x: 50 - r * 0.2, y: y - r))
            p.move(to: CGPoint(x: 51, y: y - 8))
            p.addQuadCurve(to: CGPoint(x: 51 + r, y: y - 8 - r * 0.8), control: CGPoint(x: 51 + r, y: y - 4))
            p.addQuadCurve(to: CGPoint(x: 51, y: y - 8), control: CGPoint(x: 51 + r * 0.2, y: y - 8 - r))
        }
        return p
    }()

    static let swirl: CGPath = {
        let p = CGMutablePath()
        for i in 0...60 {
            let k = Double(i) / 60, a = k * .pi * 4.4, r = 6 + k * 38
            let q = CGPoint(x: 50 + cos(a) * r, y: 50 + sin(a) * r)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        return p
    }()

    static let balloon: CGPath = {
        let p = CGMutablePath()
        p.addEllipse(in: CGRect(x: 26, y: 4, width: 48, height: 56))
        p.move(to: CGPoint(x: 45, y: 66)); p.addLine(to: CGPoint(x: 50, y: 60)); p.addLine(to: CGPoint(x: 55, y: 66)); p.closeSubpath()
        p.move(to: CGPoint(x: 50, y: 66))
        p.addCurve(to: CGPoint(x: 48, y: 98), control1: CGPoint(x: 60, y: 76), control2: CGPoint(x: 38, y: 86))
        return p
    }()

    static let lines: [FilmLine] = [heart, star, cloud, leaf, swirl, balloon].map { FilmLine($0) }

    /// Points around a heart, starting and ending at the notch. −1…1 wide.
    static func heartPoint(_ k: Double) -> CGPoint {
        let a = k * 2 * .pi
        let x = 16 * pow(sin(a), 3)
        let y = 13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)
        return CGPoint(x: x / 17, y: -y / 17)
    }
}

// MARK: - One frame

final class FilmCanvas {
    static let width: CGFloat = 1080
    static let height: CGFloat = 1920
    static let page = CGRect(x: 0, y: 0, width: width, height: height)

    let scale: CGFloat
    let bounds: CGRect
    private(set) var image = CIImage.empty()
    private var layers: [CVPixelBuffer] = []
    private var used = 0

    init(pixelWidth: Int) {
        let w = max(2, pixelWidth / 2 * 2)
        scale = CGFloat(w) / Self.width
        bounds = CGRect(x: 0, y: 0, width: CGFloat(w), height: (Self.height * scale / 2).rounded() * 2)
    }

    func begin(_ base: CIImage) {
        used = 0
        image = base.cropped(to: bounds)
    }

    func begin(color hex: UInt32) { begin(CIImage(color: ciColor(hex))) }

    func ciColor(_ hex: UInt32, _ alpha: CGFloat = 1) -> CIColor {
        CIColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }

    func add(_ layer: CIImage) { image = layer.composited(over: image) }
    func light(_ layer: CIImage) { image = layer.screened(on: image) }
    func regrade(_ change: (CIImage) -> CIImage) { image = change(image).cropped(to: bounds) }

    func pixels(_ r: CGRect) -> CGRect { CGRect(x: r.minX * scale, y: bounds.height - r.maxY * scale, width: r.width * scale, height: r.height * scale) }

    /// Stretches a baked picture over a rectangle of the page.
    func place(_ picture: CIImage, _ rect: CGRect) -> CIImage {
        let e = picture.extent
        guard e.width > 0, e.height > 0 else { return picture }
        let to = pixels(rect)
        return picture.transformed(by: CGAffineTransform(translationX: to.minX, y: to.minY).scaledBy(x: to.width / e.width, y: to.height / e.height)
            .translatedBy(x: -e.minX, y: -e.minY))
    }

    /// Turns and scales a layer around a point of the page (clockwise, in radians).
    func turn(_ layer: CIImage, _ angle: Double, about c: CGPoint, scale k: Double = 1, moved: CGSize = .zero) -> CIImage {
        let x = c.x * scale, y = bounds.height - c.y * scale
        let t = CGAffineTransform(translationX: x + moved.width * scale, y: y - moved.height * scale)
            .rotated(by: CGFloat(-angle)).scaledBy(x: CGFloat(k), y: CGFloat(k)).translatedBy(x: -x, y: -y)
        return layer.transformed(by: t)
    }

    /// The photo filling a rectangle, framed on the baby.
    func fill(_ photo: FilmPhoto, _ rect: CGRect, zoom: Double = 1, pan: CGPoint = .zero, eyeLine: CGFloat = 0.42) -> CIImage {
        let k = max(rect.width / photo.size.width, rect.height / photo.size.height) * CGFloat(zoom)
        let w = photo.size.width * k, h = photo.size.height * k
        let x = min(rect.minX, max(rect.maxX - w, rect.midX - photo.focus.x * w + pan.x))
        let y = min(rect.minY, max(rect.maxY - h, rect.minY + rect.height * eyeLine - photo.focus.y * h + pan.y))
        let t = CGAffineTransform(translationX: x * scale, y: bounds.height - (y + h) * scale).scaledBy(x: k * scale, y: k * scale)
        let e = photo.image.extent
        return photo.image.transformed(by: CGAffineTransform(translationX: -e.minX, y: -e.minY)).samplingLinear().transformed(by: t).cropped(to: pixels(rect))
    }

    func rounded(_ rect: CGRect, _ radius: CGFloat, _ hex: UInt32 = 0xFFFFFF) -> CIImage {
        let f = CIFilter.roundedRectangleGenerator()
        f.extent = pixels(rect)
        f.radius = Float(radius * scale)
        f.color = ciColor(hex)
        return f.outputImage ?? CIImage.empty()
    }

    func shadow(_ rect: CGRect, spread: CGFloat = 1, drop: CGFloat = 26, _ alpha: Double) -> CIImage {
        // The baked shape is 200 × 280 inside a 300 × 380 picture.
        let mx = rect.width * 0.25 * spread, my = rect.height * 50 / 280 * spread
        return place(FilmArt.shadow, CGRect(x: rect.minX - mx, y: rect.minY - my + drop, width: rect.width + mx * 2, height: rect.height + my * 2)).faded(alpha)
    }

    /// Paint spreading over the paper until `picture` is all there.
    func ink(_ picture: CIImage, _ map: CIImage, _ rect: CGRect, _ progress: Double) -> CIImage {
        let k: CGFloat = 8
        let bias = CGFloat(progress) * 0.98 * k
        let mask = place(map.samplingLinear(), rect)
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: -k, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: -k, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: -k, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 0)])
            .applyingFilter("CIColorClamp")
        return picture.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: CIImage(color: .clear).cropped(to: pixels(rect)), kCIInputMaskImageKey: mask])
    }

    /// A layer for type and line art, drawn on the page with its origin at the top left.
    func draw(_ body: (CGContext) -> Void) {
        if used == layers.count {
            var made: CVPixelBuffer?
            CVPixelBufferCreate(nil, Int(bounds.width), Int(bounds.height), kCVPixelFormatType_32BGRA, [
                kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary, kCVPixelBufferMetalCompatibilityKey: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &made)
            guard let made else { return }
            layers.append(made)
        }
        let buffer = layers[used]
        used += 1
        CVPixelBufferLockBaseAddress(buffer, [])
        let row = CVPixelBufferGetBytesPerRow(buffer), h = CVPixelBufferGetHeight(buffer)
        if let base = CVPixelBufferGetBaseAddress(buffer) {
            memset(base, 0, row * h)
            if let ctx = CGContext(data: base, width: CVPixelBufferGetWidth(buffer), height: h, bitsPerComponent: 8, bytesPerRow: row, space: FilmArt.sRGB,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                ctx.translateBy(x: 0, y: CGFloat(h))
                ctx.scaleBy(x: scale, y: -scale)
                ctx.interpolationQuality = .medium
                UIGraphicsPushContext(ctx)
                body(ctx)
                UIGraphicsPopContext()
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        add(CIImage(cvPixelBuffer: buffer, options: [.colorSpace: NSNull()]))
    }

    /// Brings words in one after the other. `x` is the middle of the block, or its reading edge for leading text.
    static func write(_ text: FilmText, x: CGFloat, y: CGFloat, _ t: Double, each: Double = 0.09, move: FilmMove = .rise, gone: Double = 0, glow: Double = 0) {
        guard gone < 1 else { return }
        for (i, word) in text.words.enumerated() {
            let local = t - Double(i) * each
            guard local > 0 else { continue }
            var frame = word.frame.offsetBy(dx: x, dy: y)
            var alpha: Double
            switch move {
            case .rise:
                let p = Ease.out(local / 0.7)
                frame.origin.y += CGFloat(1 - p) * text.point * 0.5
                alpha = Ease.smooth(local / 0.45)
            case .pop:
                let k = CGFloat(max(0.01, Ease.spring(local, response: 0.38, damping: 0.72)))
                frame = CGRect(x: frame.midX - frame.width * k / 2, y: frame.midY - frame.height * k / 2, width: frame.width * k, height: frame.height * k)
                alpha = min(1, local * 14)
            case .focus:
                let k = CGFloat(1.12 - 0.12 * Ease.out(local / 1.4))
                frame = CGRect(x: frame.midX - frame.width * k / 2, y: frame.midY - frame.height * k / 2, width: frame.width * k, height: frame.height * k)
                alpha = Ease.smooth(local / 1.1)
            }
            alpha *= 1 - gone
            word.image.draw(in: frame, blendMode: .normal, alpha: CGFloat(alpha))
        }
    }

    static func dot(_ picture: UIImage, _ c: CGPoint, _ r: CGFloat, _ alpha: Double, add: Bool = true) {
        guard alpha > 0.004 else { return }
        picture.draw(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2), blendMode: add ? .plusLighter : .normal, alpha: CGFloat(min(1, alpha)))
    }
}
