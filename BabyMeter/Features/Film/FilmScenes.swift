import CoreImage
import SwiftUI
import UIKit

// The four templates. Each one draws the whole film at a given second.

protocol FilmScene: AnyObject {
    func draw(_ t: Double)
}

/// What every scene needs at hand.
final class FilmStage {
    let plan: FilmPlan
    let photos: FilmPhotos
    let clips: [String: FilmClip]
    let canvas: FilmCanvas
    let type: FilmType
    private var soft: [String: CIImage] = [:]
    let bake: (CIImage, CGRect) -> CGImage?

    init(plan: FilmPlan, photos: FilmPhotos, clips: [String: FilmClip], canvas: FilmCanvas, bake: @escaping (CIImage, CGRect) -> CGImage?) {
        self.plan = plan
        self.photos = photos
        self.clips = clips
        self.canvas = canvas
        self.bake = bake
        type = FilmType(scale: canvas.scale)
    }

    /// The photo, or the clip's frame at this moment.
    func picture(_ shot: FilmShot, _ t: Double) -> FilmPhoto? {
        if let clip = clips[shot.pick.id], let frame = clip.frame(at: min(max(0, t - shot.start), shot.length)) {
            return FilmPhoto(image: frame, size: frame.extent.size, focus: CGPoint(x: 0.5, y: 0.45))
        }
        return photos.photo(shot.pick)
    }

    /// The photo out of focus, to sit behind words.
    func softPicture(_ shot: FilmShot) -> CIImage? {
        if let hit = soft[shot.pick.id] { return hit }
        guard let photo = photos.photo(shot.pick) else { return nil }
        let small = canvas.fill(photo, FilmCanvas.page, zoom: 1.12)
            .transformed(by: CGAffineTransform(scaleX: 108 / canvas.bounds.width, y: 108 / canvas.bounds.width))
        let blurred = small.clampedToExtent().applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 7])
        guard let cg = bake(blurred, CGRect(x: 0, y: 0, width: 108, height: 192)) else { return nil }
        let made = FilmArt.ci(cg).samplingLinear()
        soft[shot.pick.id] = made
        return made
    }

    func ageText(_ shot: FilmShot) -> String { shot.showsAge ? shot.pick.age : "" }
}

private let page = FilmCanvas.page
private let W = FilmCanvas.width
private let H = FilmCanvas.height

private extension UIColor {
    static func film(_ hex: UInt32, _ a: CGFloat = 1) -> UIColor { UIColor(hex: hex).withAlphaComponent(a) }
}

// MARK: - Cinema

/// Full-screen photos, a camera that never stops, warm light leaking in at every cut, film grain.
final class CinemaScene: FilmScene {
    private let s: FilmStage
    private var c: FilmCanvas { s.canvas }
    private var plan: FilmPlan { s.plan }
    private let cross = 0.9
    private let dust: [(x: Double, y: Double, r: Double, v: Double, p: Double)]
    private let bar: CGFloat = 118

    init(_ stage: FilmStage) {
        s = stage
        var dice = FilmDice(41)
        dust = (0..<26).map { _ in (dice.roll(0, 1), dice.roll(0, 1), dice.roll(10, 74), dice.roll(0.006, 0.028), dice.roll(0, 6.28)) }
    }

    func draw(_ t: Double) {
        c.begin(color: 0x0A0705)
        let titleOut = Ease.smooth((t - plan.bodyStart + 0.9) / 0.9)
        let ending = Ease.smooth((t - plan.bodyEnd + 0.2) / 1.8)

        if titleOut < 1 { opening(t) }
        for shot in plan.shots { photo(shot, t, ending) }
        if t > plan.bodyStart - 0.4 { c.add(c.place(FilmArt.vignette, page).faded(0.35 + 0.65 * Ease.smooth((t - plan.bodyStart + 0.4) / 1))) }

        c.regrade { image in
            image.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.94, kCIInputContrastKey: 1.05, kCIInputBrightnessKey: 0.0])
                .applyingFilter("CIColorMatrix", parameters: [
                    "inputRVector": CIVector(x: 1.03, y: 0.015, z: 0, w: 0), "inputGVector": CIVector(x: 0.01, y: 0.985, z: 0, w: 0),
                    "inputBVector": CIVector(x: 0, y: 0.03, z: 0.90, w: 0), "inputBiasVector": CIVector(x: 0.012, y: 0.006, z: 0.012, w: 0)])
        }
        leaks(t)

        // Two bands frame the picture, and close it at the end.
        let open = Ease.inOut((t - 0.2) / 2.2)
        let band = bar + (H / 2 - bar) * CGFloat((1 - open) * 0.55)
        let black = CIImage(color: CIColor(red: 0.02, green: 0.015, blue: 0.01, alpha: 1))
        c.add(black.cropped(to: c.pixels(CGRect(x: 0, y: 0, width: W, height: band))))
        c.add(black.cropped(to: c.pixels(CGRect(x: 0, y: H - band, width: W, height: band))))

        c.draw { ctx in
            if titleOut < 1 { title(ctx, t, titleOut) }
            for shot in plan.shots { caption(ctx, shot, t) }
            if ending > 0 { end(ctx, t) }
        }
        // Grain moves twelve times a second, like a projector.
        var dice = FilmDice(Int(t * 12))
        let dx = CGFloat(dice.roll(0, 120)), dy = CGFloat(dice.roll(0, 160))
        let grain = c.place(FilmArt.grain, CGRect(x: -dx, y: -dy, width: W + 130, height: H + 170))
        c.regrade { grain.applyingFilter("CISoftLightBlendMode", parameters: [kCIInputBackgroundImageKey: $0]) }

        let blackout = max(1 - Ease.smooth(t / 1.2), Ease.smooth((t - plan.duration + 1.0) / 0.9))
        if blackout > 0.003 { c.add(black.cropped(to: c.bounds).faded(blackout)) }
    }

    private func opening(_ t: Double) {
        guard let first = plan.shots.first, let soft = s.softPicture(first) else { return }
        let k = 1.02 + t * 0.012
        c.add(c.turn(c.place(soft, page), 0, about: CGPoint(x: W / 2, y: H / 2), scale: k).cropped(to: c.bounds).faded(0.5))
    }

    private func photo(_ shot: FilmShot, _ t: Double, _ ending: Double) {
        let isLast = shot.index == plan.shots.count - 1
        let lead = shot.index == 0 ? 1.4 : cross
        let from = shot.start - lead / 2
        let until = isLast ? plan.duration : shot.end + cross / 2
        guard t >= from, t <= until else { return }
        let a = Ease.smooth((t - from) / lead)
        guard a > 0.003, let picture = s.picture(shot, t) else { return }
        let life = min(1.25, (t - from) / (shot.length + cross))
        let push = shot.index % 2 == 0 ? 1.05 + 0.13 * life : 1.18 - 0.12 * life
        // Wide photos travel sideways across the frame; tall ones drift.
        let wide = Double(max(0, picture.aspect - 0.75))
        let travel = min(330, 40 + wide * 420) * (shot.index % 2 == 0 ? 1 : -1)
        let pan = CGPoint(x: travel * (0.5 - life), y: 26 * (life - 0.5))
        var image: CIImage
        if isWide(picture), let soft = s.softPicture(shot) {
            // A wide photo, or two faces side by side: show all of it, floating over its own blur.
            let height = min(H * 0.62, W / picture.aspect * 1.16)
            let rect = CGRect(x: 0, y: H * 0.45 - height / 2, width: W, height: height)
            let back = c.turn(c.place(soft, page), 0, about: CGPoint(x: W / 2, y: H / 2), scale: 1.05 + 0.08 * life).cropped(to: c.bounds)
            let slide = CGPoint(x: travel * 0.3 * (0.5 - life), y: 0)
            let front = c.fill(picture, rect, zoom: 1.0 + 0.07 * life, pan: slide, eyeLine: 0.5).inside(c.place(FilmArt.feather, rect))
            image = front.composited(over: back)
        } else {
            image = c.fill(picture, page, zoom: push, pan: pan, eyeLine: 0.4)
        }
        let burn = (1 - a) * 0.9
        if burn > 0.02 { image = image.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: burn]) }
        c.add(image.faded(a))
        if isLast, ending > 0, let soft = s.softPicture(shot) {
            c.add(c.turn(c.place(soft, page), 0, about: CGPoint(x: W / 2, y: H / 2), scale: 1.12).cropped(to: c.bounds).faded(ending))
            c.add(CIImage(color: CIColor(red: 0.03, green: 0.02, blue: 0.015, alpha: 1)).cropped(to: c.bounds).faded(ending * 0.6))
        }
    }

    /// Would filling the tall screen lose what matters in this photo?
    private func isWide(_ p: FilmPhoto) -> Bool {
        let kept = (W / H) / p.aspect
        if let faces = p.faces { return faces.width > kept * 0.86 }
        return p.aspect > 1.1
    }

    private func leaks(_ t: Double) {
        guard let glow = FilmArt.warmGlow.cgImage else { return }
        let sprite = FilmArt.ci(glow)
        func leak(_ x: Double, _ y: Double, _ r: Double, _ a: Double) {
            guard a > 0.01 else { return }
            c.light(c.place(sprite, CGRect(x: x - r, y: y - r * 1.5, width: r * 2, height: r * 3)).faded(a))
        }
        // One that breathes through the whole film, and one that flares at each cut.
        leak(W * 1.02 + sin(t * 0.35) * 160, H * 0.2 + cos(t * 0.27) * 260, 620, 0.24 + 0.1 * sin(t * 0.8))
        for shot in plan.shots where abs(t - shot.start) < 1.6 {
            let a = Ease.bump(t - shot.start, 0.55) * (shot.index == 0 ? 0.85 : 0.6)
            let side = shot.index % 2 == 0 ? 1.0 : -1.0
            leak(W / 2 + side * (620 - (t - shot.start) * 260), H * (0.3 + 0.4 * Double(shot.index % 3) / 2), 760, a)
        }
    }

    private func title(_ ctx: CGContext, _ t: Double, _ gone: Double) {
        for d in dust {
            let y = (d.y - t * d.v * 2).truncatingRemainder(dividingBy: 1)
            let p = CGPoint(x: (d.x + 0.03 * sin(t * 0.4 + d.p)) * W, y: (y < 0 ? y + 1 : y) * H)
            FilmCanvas.dot(FilmArt.warmGlow, p, d.r, (0.14 + 0.16 * sin(t * 1.3 + d.p)) * (1 - gone) * Ease.smooth(t / 2))
        }
        let arabic = L10n.isArabic
        let small = s.type.set(arabic ? plan.opening : plan.opening.uppercased(), font: arabic ? FilmFont.title(66, for: plan.opening) : FilmFont.title(42, for: plan.opening),
                               color: .film(0xF3DFC4), width: 860, kern: 9, lines: 2)
        let name = s.type.set(plan.name, font: FilmFont.title(256, for: plan.name), color: .film(0xFFF6E8), width: 940, kern: 3, shadow: .film(0xFFB45E, 0.55), lines: 1)
        let date = s.type.set(arabic ? plan.openingSub : plan.openingSub.uppercased(), font: FilmFont.title(arabic ? 54 : 38, for: plan.openingSub), color: .film(0xE7CFAE), width: 860, kern: 7, lines: 1)
        let top = H * 0.5 - (name.size.height + small.size.height + 60) / 2 - 20
        FilmCanvas.write(small, x: W / 2, y: top, t - 1.0, each: 0.2, move: .focus, gone: gone)
        FilmCanvas.write(name, x: W / 2, y: top + small.size.height + 14, t - 1.7, each: 0.2, move: .focus, gone: gone)
        let lineY = top + small.size.height + name.size.height + 46
        rule(ctx, W / 2, lineY, 190 * Ease.inOut((t - 2.6) / 1.3), 1 - gone)
        FilmCanvas.write(date, x: W / 2, y: lineY + 34, t - 3.0, each: 0.08, move: .focus, gone: gone)
    }

    private func rule(_ ctx: CGContext, _ x: CGFloat, _ y: CGFloat, _ half: Double, _ alpha: Double) {
        guard half > 1, alpha > 0 else { return }
        ctx.setFillColor(UIColor.film(0xF0B675, CGFloat(0.9 * alpha)).cgColor)
        ctx.fill(CGRect(x: x - half, y: y, width: half * 2, height: 3))
    }

    private func caption(_ ctx: CGContext, _ shot: FilmShot, _ t: Double) {
        let local = t - shot.start - 0.35
        let gone = Ease.smooth((t - shot.end + 0.55) / 0.45)
        guard local > 0, gone < 1 else { return }
        let age = s.ageText(shot), title = shot.pick.title
        guard !age.isEmpty || !title.isEmpty else { return }
        let rtl = L10n.isArabic
        let edge: CGFloat = 92
        let main = title.isEmpty ? age : title
        let big = s.type.set(main, font: FilmFont.title(title.isEmpty ? 74 : 112, for: main), color: .film(0xFFF8EE), width: 860, leading: true, shadow: .film(0x000000, 0.45), lines: 2, spacing: 0.98)
        let y = H - bar - 96 - big.size.height
        let mainX = FilmType.isArabic(main) ? W - edge : edge
        FilmCanvas.write(big, x: mainX, y: y, local, each: 0.1, move: .rise, gone: gone)
        if !title.isEmpty, !age.isEmpty {
            let small = s.type.set(rtl ? age : age.uppercased(), font: FilmFont.title(rtl ? 56 : 38, for: age), color: .film(0xF4C48C), width: 860, kern: 6, leading: true, shadow: .film(0x000000, 0.5), lines: 1)
            FilmCanvas.write(small, x: FilmType.isArabic(age) ? W - edge : edge, y: y - small.size.height - 14, local - 0.15, each: 0.05, move: .rise, gone: gone)
        }
        let length = 120 * Ease.inOut((local - 0.2) / 0.9)
        if length > 1 {
            ctx.setFillColor(UIColor.film(0xF0B675, CGFloat(0.95 * (1 - gone))).cgColor)
            ctx.fill(CGRect(x: rtl ? W - edge - length : edge, y: H - bar - 62, width: length, height: 4))
        }
    }

    private func end(_ ctx: CGContext, _ t: Double) {
        let local = t - plan.bodyEnd
        for d in dust {
            let y = (d.y - t * d.v * 2).truncatingRemainder(dividingBy: 1)
            let p = CGPoint(x: (d.x + 0.03 * sin(t * 0.4 + d.p)) * W, y: (y < 0 ? y + 1 : y) * H)
            FilmCanvas.dot(FilmArt.warmGlow, p, d.r, (0.14 + 0.14 * sin(t * 1.3 + d.p)) * Ease.smooth(local / 2))
        }
        let words = s.type.set(plan.closing, font: FilmFont.title(116, for: plan.closing), color: .film(0xFFF6E8), width: 900, shadow: .film(0xFFB45E, 0.5), lines: 4, spacing: 1.05)
        let y = H * 0.47 - words.size.height / 2
        FilmCanvas.write(words, x: W / 2, y: y, local - 0.5, each: 0.16, move: .focus)
        rule(ctx, W / 2, y + words.size.height + 44, 130 * Ease.inOut((local - 1.4) / 1.2), 1)
        FilmMark.draw(s, t: local - 2.2, y: H - bar - 110, color: .film(0xE7CFAE))
    }
}

/// The small line at the very end, when the parent keeps it.
enum FilmMark {
    static func draw(_ s: FilmStage, t: Double, y: CGFloat, color: UIColor) {
        guard let mark = s.plan.mark, t > 0 else { return }
        let text = s.type.set(tr("Made with \(mark)", "صُنع في \(mark)"), font: FilmFont.round(38, .medium), color: color, width: 700, lines: 1)
        FilmCanvas.write(text, x: W / 2, y: y, t, each: 0, move: .rise)
    }
}

// MARK: - Storybook

/// One long page of watercolour paper. Photos bloom into it like wet paint, and a single thread is drawn from
/// each one to the next until it closes into a heart.
final class StoryScene: FilmScene {
    private let s: FilmStage
    private var c: FilmCanvas { s.canvas }
    private var plan: FilmPlan { s.plan }

    private struct Spread {
        let center: CGPoint
        let rect: CGRect
        let tilt: Double
        let textY: CGFloat
        let doodles: [(line: FilmLine, at: CGPoint, size: CGFloat, turn: Double, color: UInt32)]
        let wash: UInt32
    }
    private var spreads: [Spread] = []
    private var thread: [FilmLine] = []
    private let endCenter: CGPoint
    private var icons: [String: FilmLine] = [:]

    private static let ink: UInt32 = 0x22304F, clay: UInt32 = 0xC9603D
    private static let colors: [UInt32] = [0xF0A98A, 0x9EC4E8, 0xF2CB6E, 0xBFAEE8, 0xA6D3A5]
    private static let pens: [UInt32] = [0xD9764F, 0x4A73A3, 0xC08A1A, 0x7560B5, 0x4F8F68]

    init(_ stage: FilmStage) {
        s = stage
        var dice = FilmDice(23)
        var y: CGFloat = 2350
        for shot in stage.plan.shots {
            let aspect = stage.photos.aspect(shot.pick)
            let size: CGSize = aspect < 0.9 ? CGSize(width: 830, height: 1080) : aspect < 1.15 ? CGSize(width: 880, height: 900) : CGSize(width: 940, height: 720)
            let hasTitle = !shot.pick.title.isEmpty
            let words: CGFloat = hasTitle ? 380 : shot.showsAge ? 170 : 0
            let side: CGFloat = shot.index % 2 == 0 ? -1 : 1
            let center = CGPoint(x: W / 2, y: y)
            let rect = CGRect(x: W / 2 + side * 22 - size.width / 2, y: y - (size.height + words) / 2, width: size.width, height: size.height)
            var doodles: [(line: FilmLine, at: CGPoint, size: CGFloat, turn: Double, color: UInt32)] = []
            let spots = [CGPoint(x: side > 0 ? 150 : W - 150, y: rect.minY - 90), CGPoint(x: side > 0 ? W - 120 : 120, y: rect.minY - 30),
                         CGPoint(x: side > 0 ? 120 : W - 120, y: rect.maxY + (words > 0 ? words * 0.55 : 90))]
            for (i, spot) in spots.enumerated() {
                let k = (shot.index * 3 + i * 2 + dice.pick(2)) % FilmDoodle.lines.count
                doodles.append((FilmDoodle.lines[k], spot, CGFloat(dice.roll(88, 138)), dice.roll(-0.3, 0.3), Self.pens[(shot.index + i) % 5]))
            }
            spreads.append(Spread(center: center, rect: rect, tilt: Double(side) * dice.roll(0.016, 0.034), textY: rect.maxY + 54, doodles: doodles,
                                  wash: Self.colors[shot.index % 5]))
            if let icon = shot.pick.icon { icons[shot.pick.id] = FilmLine(IconPathCache.parse(icon.pathData).cgPath) }
            y += 2050
        }
        endCenter = CGPoint(x: W / 2, y: y)
        makeThread()
    }

    /// Title → first photo → … → the heart at the end, with a loop on the way. It leaves each photo by the side
    /// that has no doodle and goes around the words.
    private func makeThread() {
        for i in 0...spreads.count {
            let dir: Double = i % 2 == 0 ? 1 : -1
            var stops: [CGPoint]
            if i == 0 {
                stops = [CGPoint(x: 540, y: 1130), CGPoint(x: 500, y: 1210)]
            } else {
                let r = spreads[i - 1].rect
                // Doodles sit on the left when the photo leans right (odd pages), so the thread takes the other side.
                let right = (i - 1) % 2 == 1
                let foot = Double(spreads[i - 1].center.y * 2 - r.minY)
                stops = [CGPoint(x: right ? 900 : 180, y: Double(r.maxY) - 40), CGPoint(x: right ? 990 : 90, y: Double(r.maxY) + 130),
                         CGPoint(x: right ? 900 : 180, y: foot + 60)]
            }
            let end = i == spreads.count ? CGPoint(x: Double(endCenter.x), y: Double(endCenter.y) - 250)
                : CGPoint(x: Double(spreads[i].rect.midX) + dir * 190, y: Double(spreads[i].rect.minY) + 30)
            let last = stops[stops.count - 1]
            let middle = CGPoint(x: 540 - dir * 60, y: (last.y + end.y) / 2)
            let head = Self.curve(stops + [middle], then: end)
            let tail = Self.curve([middle, end], after: last)
            // A loop where the pen crosses the open page, tangent to the way it was going.
            let turn: [CGPoint] = (1...44).map { n in
                let a = Double(n) / 44 * 2 * Double.pi
                return CGPoint(x: middle.x + dir * 66 * (1 - cos(a)), y: middle.y + 66 * sin(a))
            }
            thread.append(FilmLine([head + turn + tail]))
        }
    }

    /// A smooth line through these points.
    private static func curve(_ p: [CGPoint], after: CGPoint? = nil, then: CGPoint? = nil) -> [CGPoint] {
        var out: [CGPoint] = []
        for i in 0..<(p.count - 1) {
            let a = i > 0 ? p[i - 1] : after ?? p[i]
            let d = i + 2 < p.count ? p[i + 2] : then ?? p[i + 1]
            for n in 0..<36 { out.append(blend(a, p[i], p[i + 1], d, Double(n) / 36)) }
        }
        if let end = p.last { out.append(end) }
        return out
    }

    private static func blend(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint, _ k: Double) -> CGPoint {
        let k2 = k * k, k3 = k2 * k
        let wa: Double = (-k3 + 2 * k2 - k) / 2
        let wb: Double = (3 * k3 - 5 * k2 + 2) / 2
        let wc: Double = (-3 * k3 + 4 * k2 + k) / 2
        let wd: Double = (k3 - k2) / 2
        let x: Double = a.x * wa + b.x * wb + c.x * wc + d.x * wd
        let y: Double = a.y * wa + b.y * wb + c.y * wc + d.y * wd
        return CGPoint(x: x, y: y)
    }

    private func camera(_ t: Double) -> CGPoint {
        var y = Double(H / 2) * 0.62 + 160
        var goal = y
        for (i, shot) in plan.shots.enumerated() {
            let next = Double(spreads[i].center.y)
            y += (next - goal) * Ease.inOut((t - shot.start + 0.95) / 1.5)
            goal = next
        }
        y += (Double(endCenter.y) - goal) * Ease.inOut((t - plan.bodyEnd + 0.75) / 1.7)
        return CGPoint(x: Double(W / 2) + sin(t * 0.42) * 14, y: y + sin(t * 0.55) * 16)
    }

    func draw(_ t: Double) {
        let cam = camera(t)
        let origin = CGPoint(x: cam.x - W / 2, y: cam.y - H / 2)
        func screen(_ r: CGRect) -> CGRect { r.offsetBy(dx: -origin.x, dy: -origin.y) }

        // Paper, repeated down the page.
        let shift = origin.y - H * floor(origin.y / H)
        c.begin(color: 0xFBF5EC)
        c.add(c.place(FilmArt.paper, CGRect(x: 0, y: -shift, width: W, height: H + 1)))
        c.add(c.place(FilmArt.paper, CGRect(x: 0, y: H - shift, width: W, height: H + 1)))

        let near = plan.shots.filter { abs(spreads[$0.index].center.y - cam.y) < 2000 && t > $0.start - 1.2 }
        for shot in near {
            let sp = spreads[shot.index]
            // The wash runs ahead of the photo.
            let blot = Ease.out((t - shot.start + 0.75) / 2.2)
            guard blot > 0 else { continue }
            let big = screen(sp.rect.insetBy(dx: -sp.rect.width * 0.13, dy: -sp.rect.height * 0.12))
            let flat = CIImage(color: c.ciColor(sp.wash)).cropped(to: c.pixels(big))
            let wash = c.ink(flat, FilmArt.blotMaps[shot.index % 3], big, blot).faded(0.5)
            c.add(c.turn(wash, -sp.tilt * 2.4, about: CGPoint(x: big.midX, y: big.midY)))
        }
        c.draw { ctx in line(ctx, t, origin) }
        for shot in near {
            let sp = spreads[shot.index]
            let p = Ease.smooth((t - shot.start + 0.3) / 1.5)
            guard p > 0, let picture = s.picture(shot, t) else { continue }
            let r = screen(sp.rect)
            let life = (t - shot.start) / max(1, shot.length)
            let image = c.fill(picture, r, zoom: 1.03 + 0.07 * max(0, min(1.3, life)))
            c.add(c.turn(c.ink(image, FilmArt.inkMaps[shot.index % 3], r, p), sp.tilt, about: CGPoint(x: r.midX, y: r.midY)))
        }
        c.draw { ctx in
            for shot in near { words(ctx, shot, t, origin) }
            if t < plan.bodyStart + 1 { title(ctx, t, origin) }
            if t > plan.bodyEnd - 1 { end(ctx, t, origin) }
        }
        let fade = max(1 - Ease.smooth(t / 0.7), Ease.smooth((t - plan.duration + 0.7) / 0.7))
        if fade > 0.003 { c.add(CIImage(color: c.ciColor(0xFBF5EC)).cropped(to: c.bounds).faded(fade)) }
    }

    private func line(_ ctx: CGContext, _ t: Double, _ origin: CGPoint) {
        let color = UIColor.film(Self.clay)
        for (i, piece) in thread.enumerated() {
            let begin = i == 0 ? 1.9 : (i < plan.shots.count ? plan.shots[i].start : plan.bodyEnd) - 1.25
            let length = i == 0 ? max(1.6, plan.bodyStart - 2.0) : 1.75
            let k = Ease.clamp((t - begin) / length)
            guard k > 0 else { continue }
            guard let first = piece.strokes.first?.first, let last = piece.strokes.first?.last,
                  max(first.y, last.y) - origin.y > -300, min(first.y, last.y) - origin.y < H + 300 else { continue }
            let tip = piece.stroke(ctx, Ease.smooth(k), color: color, width: 7.5) { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) }
            if let tip, k < 1 {
                FilmCanvas.dot(FilmArt.warmGlow, tip, 52, 0.9, add: false)
                ctx.setFillColor(color.cgColor)
                ctx.fillEllipse(in: CGRect(x: tip.x - 11, y: tip.y - 11, width: 22, height: 22))
            }
        }
    }

    private func doodle(_ ctx: CGContext, _ d: FilmLine, at p: CGPoint, size: CGFloat, turn: Double, color: UInt32, _ progress: Double, box: CGFloat = 100, width: CGFloat = 6) {
        guard progress > 0 else { return }
        ctx.saveGState()
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: turn)
        let k = size / box
        d.stroke(ctx, progress, color: .film(color), width: width) { CGPoint(x: ($0.x - box / 2) * k, y: ($0.y - box / 2) * k) }
        ctx.restoreGState()
    }

    private func words(_ ctx: CGContext, _ shot: FilmShot, _ t: Double, _ origin: CGPoint) {
        let sp = spreads[shot.index], local = t - shot.start
        for (i, d) in sp.doodles.enumerated() {
            let sway = sin(t * 1.4 + Double(i) * 2) * 0.05
            doodle(ctx, d.line, at: CGPoint(x: d.at.x - origin.x, y: d.at.y - origin.y), size: d.size, turn: d.turn + sway, color: d.color,
                   Ease.smooth((local - 0.35 - Double(i) * 0.22) / 0.95))
        }
        var y = sp.textY - origin.y
        let title = shot.pick.title, age = s.ageText(shot)
        if let icon = icons[shot.pick.id] {
            doodle(ctx, icon, at: CGPoint(x: W / 2, y: y + 40), size: 92, turn: 0, color: Self.clay, Ease.smooth((local - 0.4) / 1.0), box: 24, width: 6)
            y += 92
        }
        if !title.isEmpty {
            let text = s.type.set(title, font: FilmFont.round(98, .bold), color: .film(Self.ink), width: 700, lines: 2, spacing: 0.84)
            FilmCanvas.write(text, x: W / 2, y: y, local - 0.55, each: 0.11)
            y += text.size.height + 2
        }
        if !age.isEmpty {
            let text = s.type.set(age, font: FilmFont.round(title.isEmpty ? 64 : 54, .medium), color: .film(title.isEmpty ? Self.ink : 0x7B6F78), width: 900, lines: 1)
            FilmCanvas.write(text, x: W / 2, y: y, local - 0.8, each: 0.06)
        }
    }

    private func title(_ ctx: CGContext, _ t: Double, _ origin: CGPoint) {
        let small = s.type.set(plan.opening, font: FilmFont.round(66, .medium), color: .film(0x7B6F78), width: 860, lines: 2, spacing: 0.9)
        let name = s.type.set(plan.name, font: FilmFont.round(250, .bold), color: .film(Self.clay), width: 960, lines: 1, spacing: 0.86)
        let born = s.type.set(plan.openingSub, font: FilmFont.round(56, .medium), color: .film(Self.ink), width: 860, lines: 1)
        let mid = H / 2 * 0.62 + 160 - origin.y
        let top = mid - (small.size.height + name.size.height + born.size.height) / 2
        FilmCanvas.write(small, x: W / 2, y: top, t - 0.4, each: 0.16)
        FilmCanvas.write(name, x: W / 2, y: top + small.size.height - 14, t - 1.0, each: 0.2, move: .pop)
        FilmCanvas.write(born, x: W / 2, y: top + small.size.height + name.size.height - 10, t - 1.7, each: 0.07)
        let spots: [(Int, CGFloat, CGFloat, CGFloat, Double)] = [(1, 170, -470, 120, -0.2), (2, W - 190, -520, 170, 0), (1, W - 130, -250, 78, 0.3), (0, 140, 330, 96, -0.25), (3, W - 150, 360, 150, 0.35), (5, 270, 520, 140, 0.1)]
        for (i, d) in spots.enumerated() {
            doodle(ctx, FilmDoodle.lines[d.0], at: CGPoint(x: d.1, y: mid + d.2), size: d.3, turn: d.4 + sin(t * 1.2 + Double(i)) * 0.06, color: Self.pens[i % 5],
                   Ease.smooth((t - 0.5 - Double(i) * 0.2) / 1.1))
        }
    }

    private func end(_ ctx: CGContext, _ t: Double, _ origin: CGPoint) {
        let local = t - plan.bodyEnd
        let c0 = CGPoint(x: endCenter.x - origin.x, y: endCenter.y - origin.y)
        // The thread closes into a heart around the last words.
        let k = Ease.inOut((local - 0.35) / 2.1)
        if k > 0 {
            let z = FilmDoodle.heartPoint(0)
            let r: CGFloat = 455
            let pts = (0...160).map { n -> CGPoint in
                let h = FilmDoodle.heartPoint(Double(n) / 160)
                return CGPoint(x: c0.x + h.x * r, y: c0.y - 250 + (h.y - z.y) * r)
            }
            let beat = 1 + 0.012 * sin(t * 2.4)
            ctx.saveGState()
            ctx.translateBy(x: c0.x, y: c0.y)
            ctx.scaleBy(x: beat, y: beat)
            ctx.translateBy(x: -c0.x, y: -c0.y)
            FilmLine([pts]).stroke(ctx, k, color: .film(Self.clay), width: 9)
            ctx.restoreGState()
        }
        let words = s.type.set(plan.closing, font: FilmFont.round(98, .bold), color: .film(Self.ink), width: 600, lines: 4, spacing: 0.86)
        FilmCanvas.write(words, x: W / 2, y: c0.y - 20 - words.size.height / 2, local - 0.9, each: 0.15)
        FilmMark.draw(s, t: local - 2.1, y: c0.y + 640, color: .film(0x8E8590))
    }
}

// MARK: - Night sky

/// The camera climbs through the stars. Each photo is a lit window, the moon grows from a crescent to full,
/// and at the end the stars gather into a heart.
final class NightScene: FilmScene {
    private let s: FilmStage
    private var c: FilmCanvas { s.canvas }
    private var plan: FilmPlan { s.plan }
    private struct Star { let x, y, r, depth, phase, speed: Double }
    private let stars: [Star]
    private let gather: [(x: Double, y: Double, delay: Double)]
    private static let patterns: [[CGPoint]] = [
        [CGPoint(x: 0, y: 40), CGPoint(x: 70, y: 0), CGPoint(x: 150, y: 24), CGPoint(x: 216, y: 80), CGPoint(x: 300, y: 70), CGPoint(x: 316, y: 150), CGPoint(x: 226, y: 158), CGPoint(x: 216, y: 80)],
        [CGPoint(x: 0, y: 0), CGPoint(x: 80, y: 92), CGPoint(x: 164, y: 30), CGPoint(x: 246, y: 120), CGPoint(x: 330, y: 46)],
        [CGPoint(x: 140, y: 0), CGPoint(x: 140, y: 80), CGPoint(x: 140, y: 190), CGPoint(x: 140, y: 80), CGPoint(x: 0, y: 60), CGPoint(x: 140, y: 80), CGPoint(x: 290, y: 100)],
    ]

    init(_ stage: FilmStage) {
        s = stage
        var dice = FilmDice(97)
        stars = (0..<150).map { i in
            let depth = i < 80 ? 0.25 : i < 125 ? 0.5 : 0.9
            return Star(x: dice.roll(0, 1), y: dice.roll(0, 1), r: dice.roll(2.2, 4.4) * (0.6 + depth), depth: depth, phase: dice.roll(0, 6.28), speed: dice.roll(0.8, 2.6))
        }
        gather = (0..<64).map { _ in (dice.roll(-0.1, 1.1), dice.roll(-0.1, 1.1), dice.roll(0, 0.9)) }
    }

    /// How high the camera has climbed, in page heights.
    private func climb(_ t: Double) -> Double {
        var h = t * 0.014
        for shot in plan.shots { h += 0.42 * Ease.inOut((t - shot.start + 0.75) / 1.6) }
        return h + 0.5 * Ease.inOut((t - plan.bodyEnd + 0.5) / 1.8)
    }

    func draw(_ t: Double) {
        let h = climb(t)
        c.begin(color: 0x0B1030)
        c.add(c.place(FilmArt.sky, CGRect(x: 0, y: -H * 0.12, width: W, height: H * 1.3 + min(900, h * 110))))
        c.draw { ctx in
            sky(ctx, t, h)
            moon(ctx, t)
        }
        for shot in plan.shots { window(shot, t) }
        c.draw { ctx in
            for shot in plan.shots { words(ctx, shot, t) }
            if t < plan.bodyStart + 0.5 { title(ctx, t) }
            if t > plan.bodyEnd - 0.5 { end(ctx, t) }
        }
        let fade = max(1 - Ease.smooth(t / 1.1), Ease.smooth((t - plan.duration + 0.9) / 0.8))
        if fade > 0.003 { c.add(CIImage(color: c.ciColor(0x060919)).cropped(to: c.bounds).faded(fade)) }
    }

    private func sky(_ ctx: CGContext, _ t: Double, _ h: Double) {
        let speed = (climb(t + 0.02) - climb(t - 0.02)) / 0.04
        let calm = 1 - 0.75 * Ease.smooth((t - plan.bodyEnd) / 1.6)
        for star in stars {
            let y = (star.y + h * star.depth).truncatingRemainder(dividingBy: 1)
            let p = CGPoint(x: star.x * W, y: y * (H + 60) - 30)
            let twinkle = (0.55 + 0.45 * sin(t * star.speed + star.phase)) * calm
            if star.depth > 0.8 { FilmCanvas.dot(FilmArt.whiteGlow, p, star.r * 5.5, 0.5 * twinkle) }
            // Stars stretch a little while the camera moves.
            let tail = CGFloat(max(0, speed - 0.05) * star.depth * 46)
            ctx.setFillColor(UIColor.film(star.phase > 4.4 ? 0xFFE3B0 : 0xFFFFFF, CGFloat(0.35 + 0.65 * twinkle * star.depth + 0.1)).cgColor)
            ctx.fillEllipse(in: CGRect(x: p.x - star.r / 2, y: p.y - star.r / 2 - tail, width: star.r, height: star.r + tail))
        }
        for shot in plan.shots where shot.index % 2 == 1 {
            let k = (t - shot.start + 0.5) / 0.9
            guard k > 0, k < 1 else { continue }
            let from = CGPoint(x: W * (shot.index % 4 == 1 ? 0.95 : 0.35), y: H * 0.05)
            let q = Ease.smooth(k)
            let a = CGPoint(x: from.x - 760 * q, y: from.y + 420 * q)
            for n in 0..<22 {
                let back = Double(n) * 11
                FilmCanvas.dot(FilmArt.whiteGlow, CGPoint(x: a.x + back * 0.87, y: a.y - back * 0.48), 15 - Double(n) * 0.55, sin(k * .pi) * (1 - Double(n) / 22) * 0.75)
            }
        }
    }

    /// Crescent at the start, full at the end.
    private func moon(_ ctx: CGContext, _ t: Double) {
        let life = Ease.clamp((t - 0.5) / max(1, plan.bodyEnd - 0.5))
        let rise = Ease.out((t - 0.3) / 3.2)
        let ending = Ease.inOut((t - plan.bodyEnd + 0.4) / 2)
        let r = 84.0 + 44 * ending
        let away = Ease.inOut((t - plan.bodyStart + 0.9) / 1.6)
        let c0 = CGPoint(x: Double(W) * (0.5 + 0.30 * away * (1 - ending)), y: Double(H) * (0.30 - 0.185 * away + 0.04 * ending) + (1 - rise) * 420)
        FilmCanvas.dot(FilmArt.warmGlow, c0, CGFloat(r * 4.6), (0.22 + 0.34 * life) * rise)
        FilmCanvas.dot(FilmArt.whiteGlow, c0, CGFloat(r * 2.2), (0.18 + 0.3 * life) * rise)
        ctx.saveGState()
        ctx.translateBy(x: c0.x, y: c0.y)
        ctx.rotate(by: -0.42)
        ctx.setFillColor(UIColor.film(0x3A4180, 0.75 * rise).cgColor)
        ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
        let lit = 0.16 + 0.84 * life
        let path = CGMutablePath()
        path.addArc(center: .zero, radius: r, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
        // The inner edge is half an ellipse: it bulges towards the dark side as the moon fills.
        let bulge = (2 * lit - 1) * r
        for n in 0...40 {
            let a = Double.pi / 2 + Double(n) / 40 * .pi
            path.addLine(to: CGPoint(x: cos(a) * bulge, y: sin(a) * r))
        }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(UIColor.film(0xFFEBC2, rise).cgColor)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.clip()
        for (x, y, q) in [(0.34, -0.3, 0.2), (0.52, 0.22, 0.14), (0.08, 0.42, 0.17), (-0.3, -0.12, 0.23), (-0.42, 0.4, 0.12), (0.12, -0.02, 0.09)] {
            ctx.setFillColor(UIColor.film(0xEFCF98, 0.6 * rise).cgColor)
            ctx.fillEllipse(in: CGRect(x: (x - q) * r, y: (y - q) * r, width: 2 * q * r, height: 2 * q * r))
        }
        ctx.restoreGState()
    }

    private func frame(_ aspect: CGFloat) -> CGRect {
        let size: CGSize = aspect < 0.9 ? CGSize(width: 800, height: 1050) : aspect < 1.15 ? CGSize(width: 860, height: 880) : CGSize(width: 930, height: 720)
        return CGRect(x: (W - size.width) / 2, y: H * 0.525 - size.height / 2, width: size.width, height: size.height)
    }

    private func window(_ shot: FilmShot, _ t: Double) {
        let inT = (t - shot.start + 0.12) / 1.2, outT = (t - shot.end + 0.62) / 0.78
        guard inT > 0, outT < 1, let picture = s.picture(shot, t) else { return }
        let a = Ease.smooth(inT * 2.6) * (1 - Ease.smooth(outT * 1.1))
        guard a > 0.003 else { return }
        let still = s.photos.aspect(shot.pick)
        let r = frame(still)
        // Comes up from below, floats, and is left behind as the camera climbs.
        let y = (1 - Ease.out(inT)) * -620 + Ease.into(outT) * 900 + sin(t * 0.9 + Double(shot.index)) * 9
        let tilt = (shot.index % 2 == 0 ? 1 : -1) * (0.012 + 0.03 * (1 - Ease.out(inT))) + sin(t * 0.6) * 0.004
        let k = 0.92 + 0.08 * Ease.out(inT) - 0.06 * Ease.into(outT)
        let life = Ease.clamp((t - shot.start + 0.4) / (shot.length + 0.8))
        let mid = CGPoint(x: r.midX, y: r.midY)
        func pose(_ image: CIImage) -> CIImage { c.turn(image, tilt, about: mid, scale: k, moved: CGSize(width: 0, height: y)) }
        if let glow = FilmArt.warmGlow.cgImage {
            let g = c.place(FilmArt.ci(glow), r.insetBy(dx: -r.width * 0.42, dy: -r.height * 0.34))
            c.light(pose(g).faded(a * 0.5))
        }
        let edge = c.rounded(r.insetBy(dx: -7, dy: -7), 70, 0xFFE9C4)
        c.add(pose(edge).faded(a * 0.92))
        let photo = c.fill(picture, r, zoom: 1.03 + 0.09 * life, pan: CGPoint(x: 0, y: 14 * (life - 0.5))).inside(c.rounded(r, 64))
        c.add(pose(photo).faded(a))
    }

    private func words(_ ctx: CGContext, _ shot: FilmShot, _ t: Double) {
        let local = t - shot.start - 0.35
        let gone = Ease.smooth((t - shot.end + 0.5) / 0.42)
        guard local > 0, gone < 1 else { return }
        let r = frame(s.photos.aspect(shot.pick))
        // A small constellation in the clear sky beside the moon.
        let stars = Self.patterns[shot.index % Self.patterns.count]
        let at = CGPoint(x: 120, y: 190)
        let drawn = Ease.clamp(local / 1.6) * Double(stars.count - 1)
        ctx.setLineWidth(2.5)
        ctx.setStrokeColor(UIColor.film(0xFFE3B0, CGFloat(0.55 * (1 - gone))).cgColor)
        for n in 1..<stars.count {
            let part = CGFloat(Ease.clamp(drawn - Double(n - 1)))
            guard part > 0 else { break }
            let a = stars[n - 1], b = stars[n]
            ctx.beginPath()
            ctx.move(to: CGPoint(x: at.x + a.x, y: at.y + a.y))
            ctx.addLine(to: CGPoint(x: at.x + a.x + (b.x - a.x) * part, y: at.y + a.y + (b.y - a.y) * part))
            ctx.strokePath()
        }
        for (n, p) in stars.enumerated() {
            let on = Ease.smooth(drawn - Double(n) + 1) * (1 - gone)
            FilmCanvas.dot(FilmArt.warmGlow, CGPoint(x: at.x + p.x, y: at.y + p.y), 21, on * 0.9)
            FilmCanvas.dot(FilmArt.whiteGlow, CGPoint(x: at.x + p.x, y: at.y + p.y), 9, on)
        }
        let title = shot.pick.title, age = s.ageText(shot)
        var y = r.maxY + 62
        if !title.isEmpty {
            let text = s.type.set(title, font: FilmFont.round(98, .semibold), color: .film(0xFFF4DF), width: 940, shadow: .film(0x0B1030, 0.6), lines: 2, spacing: 0.84)
            FilmCanvas.write(text, x: W / 2, y: y, local - 0.2, each: 0.12, move: .focus, gone: gone)
            y += text.size.height
        }
        if !age.isEmpty {
            let text = s.type.set(age, font: FilmFont.round(title.isEmpty ? 64 : 56, .medium), color: .film(0xF2CF7A), width: 940, lines: 1)
            FilmCanvas.write(text, x: W / 2, y: y, local - 0.4, each: 0.07, move: .focus, gone: gone)
        }
    }

    private func title(_ ctx: CGContext, _ t: Double) {
        let gone = Ease.smooth((t - plan.bodyStart + 0.8) / 0.7)
        let small = s.type.set(plan.opening, font: FilmFont.round(66, .medium), color: .film(0xD9D3F2), width: 860, lines: 2, spacing: 0.9)
        let name = s.type.set(plan.name, font: FilmFont.round(244, .bold), color: .film(0xFFEFCF), width: 960, shadow: .film(0xFFC98A, 0.75), lines: 1, spacing: 0.88)
        let born = s.type.set(plan.openingSub, font: FilmFont.round(56, .medium), color: .film(0xF2CF7A), width: 860, lines: 1)
        let y = H * 0.47
        FilmCanvas.write(small, x: W / 2, y: y, t - 1.1, each: 0.18, move: .focus, gone: gone)
        FilmCanvas.write(name, x: W / 2, y: y + small.size.height - 6, t - 1.9, each: 0.2, move: .focus, gone: gone)
        FilmCanvas.write(born, x: W / 2, y: y + small.size.height + name.size.height, t - 2.8, each: 0.09, move: .focus, gone: gone)
    }

    private func end(_ ctx: CGContext, _ t: Double) {
        let local = t - plan.bodyEnd
        let mid = CGPoint(x: Double(W) / 2, y: Double(H) * 0.57), r = 400.0
        var points: [CGPoint] = []
        var arrived = 0.0
        for (n, g) in gather.enumerated() {
            let k = Ease.inOut((local + 0.2 - g.delay) / 1.7)
            arrived += k
            let to = FilmDoodle.heartPoint(Double(n) / Double(gather.count))
            let target = CGPoint(x: mid.x + to.x * r, y: mid.y + to.y * r)
            let p = CGPoint(x: g.x * W + (target.x - g.x * W) * k, y: g.y * H + (target.y - g.y * H) * k)
            points.append(p)
            let a = Ease.smooth((local + 0.4) / 0.7) * (0.75 + 0.25 * sin(t * 3 + Double(n)))
            FilmCanvas.dot(FilmArt.warmGlow, p, 30, a * 0.8)
            FilmCanvas.dot(FilmArt.whiteGlow, p, 11, a)
        }
        let link = Ease.smooth((arrived / Double(gather.count) - 0.9) / 0.1)
        if link > 0, let first = points.first {
            ctx.setStrokeColor(UIColor.film(0xFFE3B0, CGFloat(0.5 * link)).cgColor)
            ctx.setLineWidth(3)
            ctx.beginPath()
            ctx.addLines(between: points + [first])
            ctx.strokePath()
        }
        let words = s.type.set(plan.closing, font: FilmFont.round(84, .semibold), color: .film(0xFFF4DF), width: 560, lines: 4, spacing: 0.88)
        FilmCanvas.write(words, x: W / 2, y: mid.y - 40 - words.size.height / 2, local - 1.0, each: 0.17, move: .focus)
        FilmMark.draw(s, t: local - 2.4, y: H - 190, color: .film(0xAEB4CF))
    }
}

// MARK: - Joy

/// Colour changes on the beat, photos land like stickers, words bounce, and it ends in confetti.
final class JoyScene: FilmScene {
    private let s: FilmStage
    private var c: FilmCanvas { s.canvas }
    private var plan: FilmPlan { s.plan }
    /// Quick photos share the screen in twos and threes.
    private let groups: [[FilmShot]]
    private struct Piece { let x, vx, vy, spin, size, delay: Double; let color: UInt32; let kind: Int }
    private let confetti: [Piece]
    /// The photos that come back at the end.
    private let favourites: [FilmShot]

    private static let grounds: [UInt32] = [0xFFC94D, 0xF4785B, 0x7EC4F2, 0x9BD49A, 0xB9A3F0, 0xFF9DB0]
    private static let ink: UInt32 = 0x22304F
    private static let party: [UInt32] = [0xFFFFFF, 0xF4785B, 0xFFC94D, 0x7EC4F2, 0x9BD49A, 0xB9A3F0]

    init(_ stage: FilmStage) {
        s = stage
        var out: [[FilmShot]] = []
        var run: [FilmShot] = []
        func flush() {
            // Threes, but never a lonely one at the end.
            var left = run[...]
            while !left.isEmpty {
                let n = left.count == 4 ? 2 : min(3, left.count)
                out.append(Array(left.prefix(n)))
                left = left.dropFirst(n)
            }
            run = []
        }
        for shot in stage.plan.shots {
            if shot.length <= 1.7, !shot.pick.isFirst, shot.pick.title.isEmpty, stage.clips[shot.pick.id] == nil { run.append(shot) } else { flush(); out.append([shot]) }
        }
        flush()
        groups = out
        favourites = Array(stage.plan.shots.sorted { $0.pick.score > $1.pick.score }.prefix(6))
        var dice = FilmDice(55)
        confetti = (0..<110).map { i in
            Piece(x: dice.roll(-0.05, 1.05), vx: dice.roll(-190, 190), vy: dice.roll(-1700, -500), spin: dice.roll(-7, 7), size: dice.roll(16, 40),
                  delay: dice.roll(0, 0.35), color: Self.party[i % Self.party.count], kind: dice.pick(3))
        }
    }

    private var beat: Double { plan.track.beat }
    /// A small push on every beat.
    private func pulse(_ t: Double, _ amount: Double) -> Double {
        let phase = (t / beat).truncatingRemainder(dividingBy: 1)
        return 1 + amount * exp(-phase * 5)
    }

    func draw(_ t: Double) {
        c.begin(color: Self.grounds[0])
        let ending = plan.bodyEnd - 0.12
        // Grounds: each group opens its own colour from a point on screen.
        c.draw { ctx in
            ground(ctx, Self.grounds[0], CGPoint(x: W / 2, y: H / 2), 1, t)
            for (i, g) in groups.enumerated() {
                let from = g[0].start - 0.12
                guard t > from, t < (g.last?.end ?? 0) + 0.7 else { continue }
                let spot = CGPoint(x: W * [0.5, 0.05, 0.95, 0.5][i % 4], y: H * [0.95, 0.3, 0.7, 0.05][i % 4])
                ground(ctx, Self.grounds[(i + 1) % Self.grounds.count], spot, Ease.out((t - from) / 0.42), t)
            }
            if t > ending { ground(ctx, 0xF4785B, CGPoint(x: W / 2, y: H / 2), Ease.out((t - ending) / 0.5), t) }
            if t < plan.bodyStart + 0.4 { shapes(ctx, t, 0, Ease.smooth((t - plan.bodyStart + 0.42) / 0.28)) }
            for (i, g) in groups.enumerated() where t > g[0].start - 0.1 && t < (g.last?.end ?? 0) + 0.12 {
                shapes(ctx, t - g[0].start, i + 1, 0)
            }
        }
        for (i, g) in groups.enumerated() where t > g[0].start - 0.14 && t < (g.last?.end ?? 0) + 0.3 {
            if g.count == 1 { sticker(g[0], i, t) } else { bands(g, i, t) }
        }
        if t > ending - 2.5 { s.photos.prepare(Array(favourites.map(\.pick))) }
        if t > ending { wall(t) }
        c.draw { ctx in
            if t < plan.bodyStart + 0.4 { title(ctx, t) }
            for (i, g) in groups.enumerated() where g.count == 1 { words(ctx, g[0], i, t) }
            for (i, g) in groups.enumerated() where g.count > 1 { ageOnly(ctx, g, i, t) }
            if t > ending { end(ctx, t) }
        }
        let fade = Ease.smooth((t - plan.duration + 0.5) / 0.45)
        if fade > 0.003 { c.add(CIImage(color: c.ciColor(0xF4785B)).cropped(to: c.bounds).faded(fade)) }
    }

    private func ground(_ ctx: CGContext, _ color: UInt32, _ at: CGPoint, _ k: Double, _ t: Double) {
        guard k > 0 else { return }
        ctx.saveGState()
        if k < 1 {
            let r = 2250 * k
            ctx.addEllipse(in: CGRect(x: at.x - r, y: at.y - r, width: 2 * r, height: 2 * r))
            ctx.clip()
        }
        ctx.setFillColor(UIColor.film(color).cgColor)
        ctx.fill(page)
        // Rays turning slowly behind everything.
        ctx.setFillColor(UIColor.white.withAlphaComponent(0.13).cgColor)
        ctx.translateBy(x: W / 2, y: H * 0.46)
        ctx.rotate(by: t * 0.12)
        for n in 0..<10 {
            let a = Double(n) * .pi / 5
            ctx.beginPath()
            ctx.move(to: .zero)
            ctx.addLine(to: CGPoint(x: cos(a) * 1700, y: sin(a) * 1700))
            ctx.addLine(to: CGPoint(x: cos(a + .pi / 10) * 1700, y: sin(a + .pi / 10) * 1700))
            ctx.closePath()
            ctx.fillPath()
        }
        ctx.restoreGState()
    }

    private func shapes(_ ctx: CGContext, _ t: Double, _ seed: Int, _ gone: Double) {
        guard gone < 1 else { return }
        var dice = FilmDice(seed * 31 + 5)
        let spots: [(CGFloat, CGFloat)] = [(0.1, 0.09), (0.88, 0.13), (0.06, 0.47), (0.95, 0.52), (0.13, 0.93), (0.9, 0.9), (0.5, 0.045)]
        for (i, spot) in spots.enumerated() {
            let k = Ease.spring(t - 0.08 - Double(i) * 0.06, response: 0.5, damping: 0.5) * (1 - gone)
            let size = dice.roll(70, 150) * max(0, k) * pulse(t + Double(i) * 0.12, 0.08)
            let color = UIColor.film(Self.party[dice.pick(Self.party.count)])
            let turn = dice.roll(-0.6, 0.6) + sin(t * 2.2 + Double(i)) * 0.14
            let kind = dice.pick(5)
            guard size > 2 else { continue }
            ctx.saveGState()
            ctx.translateBy(x: spot.0 * W + CGFloat(dice.roll(-30, 30)), y: spot.1 * H)
            ctx.rotate(by: turn)
            ctx.setFillColor(color.cgColor)
            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(size * 0.17)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            switch kind {
            case 0: ctx.fillEllipse(in: CGRect(x: -size / 2, y: -size / 2, width: size, height: size))
            case 1: ctx.strokeEllipse(in: CGRect(x: -size / 2, y: -size / 2, width: size, height: size))
            case 2, 3:
                let path = kind == 2 ? FilmDoodle.star : FilmDoodle.heart
                ctx.scaleBy(x: size / 80, y: size / 80)
                ctx.translateBy(x: -50, y: -50)
                ctx.addPath(path)
                ctx.fillPath()
            default:
                ctx.beginPath()
                for n in 0...30 {
                    let q = CGPoint(x: (Double(n) / 30 - 0.5) * size * 2, y: sin(Double(n) / 30 * .pi * 4) * size * 0.26)
                    if n == 0 { ctx.move(to: q) } else { ctx.addLine(to: q) }
                }
                ctx.strokePath()
            }
            ctx.restoreGState()
        }
    }

    private func sticker(_ shot: FilmShot, _ i: Int, _ t: Double) {
        guard let picture = s.picture(shot, t) else { return }
        let aspect = s.photos.aspect(shot.pick)
        let size: CGSize = aspect < 0.9 ? CGSize(width: 800, height: 1020) : aspect < 1.15 ? CGSize(width: 860, height: 860) : CGSize(width: 920, height: 700)
        let hasWords = !shot.pick.title.isEmpty || shot.showsAge
        let r = CGRect(x: (W - size.width) / 2, y: H * (hasWords ? 0.43 : 0.5) - size.height / 2, width: size.width, height: size.height)
        let local = t - shot.start + 0.05
        let k = Ease.spring(local, response: 0.46, damping: 0.6)
        let out = Ease.into((t - shot.end + 0.02) / 0.28)
        guard k > 0.01, out < 1 else { return }
        let side = i % 2 == 0 ? 1.0 : -1.0
        let tilt = side * (0.05 + 0.22 * (1 - min(1.3, k))) + sin(t * 1.7) * 0.012 + side * out * 0.4
        let mid = CGPoint(x: r.midX, y: r.midY)
        let scale = (0.35 + 0.65 * k) * pulse(t, 0.014)
        let move = CGSize(width: side * out * 1300, height: (1 - min(1, k)) * -240)
        func pose(_ image: CIImage) -> CIImage { c.turn(image, tilt, about: mid, scale: scale, moved: move) }
        let a = Ease.smooth(local / 0.05)
        c.add(pose(c.shadow(r.insetBy(dx: -24, dy: -24), 0.34)).faded(a))
        c.add(pose(c.rounded(r.insetBy(dx: -24, dy: -24), 82)).faded(a))
        let photo = c.fill(picture, r, zoom: 1.02 + 0.06 * Ease.clamp(local / shot.length)).inside(c.rounded(r, 60))
        c.add(pose(photo).faded(a))
    }

    /// Two or three photos slide in as bands, one per beat step.
    private func bands(_ g: [FilmShot], _ i: Int, _ t: Double) {
        let gap: CGFloat = 26
        let height = (H - 220 - gap * CGFloat(g.count - 1)) / CGFloat(g.count)
        let end = g.last?.end ?? 0
        let out = Ease.into((t - end + 0.02) / 0.28)
        for (n, shot) in g.enumerated() {
            let local = t - shot.start + 0.05
            guard local > 0, out < 1, let picture = s.picture(shot, t) else { continue }
            let k = Ease.spring(local, response: 0.42, damping: 0.68)
            let side: Double = (n + i) % 2 == 0 ? 1 : -1
            let r = CGRect(x: 60, y: 110 + CGFloat(n) * (height + gap), width: W - 120, height: height)
            let x = side * (1 - k) * 1200 - side * out * 1300
            let mid = CGPoint(x: r.midX, y: r.midY)
            func pose(_ image: CIImage) -> CIImage { c.turn(image, side * 0.012, about: mid, scale: pulse(t, 0.01), moved: CGSize(width: x, height: 0)) }
            c.add(pose(c.rounded(r.insetBy(dx: -14, dy: -14), 62)))
            c.add(pose(c.fill(picture, r, zoom: 1.02 + 0.07 * Ease.clamp(local / 3), eyeLine: 0.46).inside(c.rounded(r, 50))))
        }
    }

    private func title(_ ctx: CGContext, _ t: Double) {
        let gone = Ease.into((t - plan.bodyStart + 0.42) / 0.28)
        guard gone < 1 else { return }
        let small = s.type.set(plan.opening, font: FilmFont.round(84, .bold), color: .film(Self.ink), width: 900, lines: 2, spacing: 0.84)
        let name = s.type.set(plan.name, font: FilmFont.round(270, .heavy), color: .film(0xFFFFFF), width: 980, lines: 1, spacing: 0.84)
        let born = s.type.set(plan.openingSub, font: FilmFont.round(54, .bold), color: .film(Self.ink), width: 760, lines: 1)
        let y = H * 0.36
        ctx.saveGState()
        let k = pulse(t, 0.02) * (1 - gone * 0.3)
        ctx.translateBy(x: W / 2, y: H * 0.48)
        ctx.scaleBy(x: k, y: k)
        ctx.rotate(by: -0.045)
        ctx.translateBy(x: -W / 2, y: -H * 0.48)
        FilmCanvas.write(small, x: W / 2, y: y, t - beat, each: beat / 2, move: .pop, gone: gone)
        FilmCanvas.write(name, x: W / 2, y: y + small.size.height - 10, t - beat * 3, each: beat / 2, move: .pop, gone: gone)
        let chipK = Ease.spring(t - beat * 5, response: 0.42, damping: 0.6)
        if chipK > 0.01 {
            let cy = y + small.size.height + name.size.height + 40
            let w = (born.size.width + 90) * chipK, h = 100 * chipK
            ctx.setFillColor(UIColor.white.withAlphaComponent(1 - gone).cgColor)
            ctx.addPath(UIBezierPath(roundedRect: CGRect(x: W / 2 - w / 2, y: cy - h / 2, width: w, height: h), cornerRadius: h / 2).cgPath)
            ctx.fillPath()
            FilmCanvas.write(born, x: W / 2, y: cy - born.size.height / 2, t - beat * 5, each: 0, move: .pop, gone: gone)
        }
        ctx.restoreGState()
    }

    private func words(_ ctx: CGContext, _ shot: FilmShot, _ i: Int, _ t: Double) {
        let local = t - shot.start - 0.12
        let gone = Ease.smooth((t - shot.end + 0.16) / 0.16)
        guard local > 0, gone < 1 else { return }
        let title = shot.pick.title, age = s.ageText(shot)
        var y = H * 0.74
        if !title.isEmpty {
            let text = s.type.set(title, font: FilmFont.round(118, .heavy), color: .film(Self.ink), width: 960, lines: 2, spacing: 0.76)
            ctx.saveGState()
            ctx.translateBy(x: W / 2, y: y + text.size.height / 2)
            ctx.rotate(by: i % 2 == 0 ? -0.03 : 0.03)
            ctx.translateBy(x: -W / 2, y: -(y + text.size.height / 2))
            FilmCanvas.write(text, x: W / 2, y: y, local, each: beat / 4, move: .pop, gone: gone)
            ctx.restoreGState()
            y += text.size.height + 34
        } else {
            y += 40
        }
        if !age.isEmpty { chip(ctx, age, CGPoint(x: W / 2, y: y + 40), local - 0.22, gone) }
    }

    private func ageOnly(_ ctx: CGContext, _ g: [FilmShot], _ i: Int, _ t: Double) {
        guard let shot = g.first(where: \.showsAge), let end = g.last?.end else { return }
        chip(ctx, shot.pick.age, CGPoint(x: W / 2, y: H - 100), t - shot.start - 0.2, Ease.smooth((t - end + 0.16) / 0.16))
    }

    private func chip(_ ctx: CGContext, _ string: String, _ p: CGPoint, _ t: Double, _ gone: Double) {
        let k = Ease.spring(t, response: 0.4, damping: 0.58)
        guard k > 0.01, gone < 1 else { return }
        let text = s.type.set(string, font: FilmFont.round(54, .bold), color: .film(0xFFFFFF), width: 860, lines: 1)
        let w = (text.size.width + 84) * k, h = 98 * k
        ctx.setFillColor(UIColor.film(Self.ink, CGFloat(1 - gone)).cgColor)
        ctx.addPath(UIBezierPath(roundedRect: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), cornerRadius: h / 2).cgPath)
        ctx.fillPath()
        FilmCanvas.write(text, x: p.x, y: p.y - text.size.height / 2, t, each: 0, move: .pop, gone: gone)
    }

    /// The favourites come back one by one around the last words.
    private func wall(_ t: Double) {
        let spots: [(CGFloat, CGFloat, Double)] = [(0.23, 0.17, -0.09), (0.77, 0.19, 0.08), (0.5, 0.115, 0.02), (0.22, 0.83, 0.07), (0.78, 0.81, -0.08), (0.5, 0.885, 0.03)]
        for (n, shot) in favourites.enumerated() {
            let local = t - plan.bodyEnd - Double(n) * beat / 2
            let k = Ease.spring(local, response: 0.42, damping: 0.55)
            guard k > 0.01, let photo = s.photos.photo(shot.pick) else { continue }
            let spot = spots[n]
            let r = CGRect(x: spot.0 * W - 165, y: spot.1 * H - 200, width: 330, height: 400)
            let mid = CGPoint(x: r.midX, y: r.midY)
            func pose(_ image: CIImage) -> CIImage { c.turn(image, spot.2 + sin(t * 1.8 + Double(n)) * 0.02, about: mid, scale: k * pulse(t, 0.02)) }
            c.add(pose(c.shadow(r.insetBy(dx: -14, dy: -14), 0.28)))
            c.add(pose(c.rounded(r.insetBy(dx: -14, dy: -14), 50)))
            c.add(pose(c.fill(photo, r).inside(c.rounded(r, 38))))
        }
    }

    private func end(_ ctx: CGContext, _ t: Double) {
        let local = t - plan.bodyEnd
        let words = s.type.set(plan.closing, font: FilmFont.round(150, .heavy), color: .film(0xFFFFFF), width: 960, lines: 3, spacing: 0.78)
        ctx.saveGState()
        let k = pulse(t, 0.025)
        ctx.translateBy(x: W / 2, y: H / 2)
        ctx.scaleBy(x: k, y: k)
        ctx.rotate(by: -0.03)
        ctx.translateBy(x: -W / 2, y: -H / 2)
        FilmCanvas.write(words, x: W / 2, y: H / 2 - words.size.height / 2, local - beat / 2, each: beat / 2, move: .pop)
        ctx.restoreGState()
        for p in confetti {
            let q = local - p.delay
            guard q > 0 else { continue }
            // Thrown from below, slowed by air, then fluttering down.
            let drag = 1 - exp(-1.5 * q)
            let y = Double(H) * 1.03 + p.vy * 1.6 * drag + 300 * q * q * 0.5 + 120 * q
            let x = p.x * Double(W) + p.vx * drag * 1.4 + sin(q * 3 + p.spin) * 26
            guard y < Double(H) + 60 else { continue }
            ctx.saveGState()
            ctx.translateBy(x: x, y: y)
            ctx.rotate(by: p.spin * q)
            ctx.scaleBy(x: 1, y: cos(q * abs(p.spin) * 1.3 + p.x * 6))
            ctx.setFillColor(UIColor.film(p.color).cgColor)
            switch p.kind {
            case 0: ctx.fill(CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2))
            case 1: ctx.fillEllipse(in: CGRect(x: -p.size / 3, y: -p.size / 3, width: p.size * 0.66, height: p.size * 0.66))
            default: ctx.fill(CGRect(x: -p.size / 8, y: -p.size / 2, width: p.size / 4, height: p.size))
            }
            ctx.restoreGState()
        }
        FilmMark.draw(s, t: local - 1.6, y: H / 2 + words.size.height / 2 + 40, color: .film(0xFFFFFF, 0.9))
    }
}
