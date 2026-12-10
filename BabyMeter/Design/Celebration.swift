import SwiftUI

// Celebrations for the moments that make a parent's heart jump: a milestone reached,
// a first saved, a month completed. Confetti physics adapted from Motionary's
// "Confetti" effect (MIT, github.com/alanfeiyuchang/motionary-ios-animations).

struct ConfettiPiece {
    let vx: Double
    let vy: Double
    let color: Color
    let width: Double
    let height: Double
    let spin: Double
    let flutter: Double
    let phase: Double
    let kind: Int // 0 rect · 1 dot · 2 streamer · 3 heart
}

struct ConfettiBurst: Identifiable {
    let id = UUID()
    let start: Date
    let origin: UnitPoint
    let gravity: Double
    let pieces: [ConfettiPiece]
}

enum ConfettiPhysics {
    static let drag = 2.1
    static let life = 2.9
    static let colors: [Color] = [
        Color(light: 0xC06B4E, dark: 0xE08A6C), Color(light: 0xE2BD6B, dark: 0xE2BD6B),
        Color(light: 0x9DBA9F, dark: 0x9DBA9F), Color(light: 0x9FB7D0, dark: 0x9FB7D0),
        Color(light: 0xEBA9A2, dark: 0xEBA9A2), Color(light: 0xF6ECD6, dark: 0xF6ECD6),
    ]

    static func burst(count: Int, origin: UnitPoint, direction: Double = -90, spread: Double = 60, speed: ClosedRange<Double> = 320...720) -> ConfettiBurst {
        let pieces = (0..<count).map { _ -> ConfettiPiece in
            let angle = (direction + Double.random(in: -spread...spread)) * .pi / 180
            let v = Double.random(in: speed)
            let kind = [0, 0, 1, 2, 3, 3].randomElement() ?? 0
            return ConfettiPiece(
                vx: cos(angle) * v, vy: sin(angle) * v,
                color: colors.randomElement() ?? .pink,
                width: kind == 1 ? 7 : (kind == 3 ? 11 : Double.random(in: 6...9)),
                height: kind == 1 ? 7 : (kind == 2 ? Double.random(in: 12...17) : (kind == 3 ? 11 : Double.random(in: 8...11))),
                spin: Double.random(in: -8...8),
                flutter: Double.random(in: 6...13),
                phase: Double.random(in: 0...(2 * .pi)),
                kind: kind)
        }
        return ConfettiBurst(start: .now, origin: origin, gravity: 820, pieces: pieces)
    }

    static func draw(_ burst: ConfettiBurst, in context: inout GraphicsContext, size: CGSize, now: Date) {
        let age = now.timeIntervalSince(burst.start)
        guard age >= 0, age < life else { return }
        let k = drag, g = burst.gravity
        let decay = 1 - exp(-k * age)
        let fade = min(1, (life - age) / 0.7)
        let ox = Double(size.width) * Double(burst.origin.x)
        let oy = Double(size.height) * Double(burst.origin.y)
        let heart = IconShape(icon: .social).path(in: CGRect(x: -5.5, y: -5.5, width: 11, height: 11))
        for piece in burst.pieces {
            let x = ox + piece.vx / k * decay
            let y = oy + g / k * age + (piece.vy - g / k) / k * decay
            var layer = context
            layer.opacity = fade
            layer.translateBy(x: x, y: y)
            layer.rotate(by: .radians(piece.spin * age + piece.phase))
            layer.scaleBy(x: cos(piece.flutter * age + piece.phase), y: 1)
            let rect = CGRect(x: -piece.width / 2, y: -piece.height / 2, width: piece.width, height: piece.height)
            switch piece.kind {
            case 1: layer.fill(Path(ellipseIn: rect), with: .color(piece.color))
            case 2: layer.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(piece.color))
            case 3: layer.fill(heart, with: .color(piece.color))
            default: layer.fill(Path(rect), with: .color(piece.color))
            }
        }
    }
}

@MainActor
@Observable
final class Celebrations {
    static let shared = Celebrations()

    struct Moment: Identifiable, Equatable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: BMIcon
        let big: Bool
    }

    private(set) var banner: Moment?
    private(set) var bursts: [ConfettiBurst] = []

    /// Fires confetti and a banner. `delay` lets a sheet finish closing first.
    func celebrate(_ title: String, subtitle: String, icon: BMIcon = .sparkle, big: Bool = false, delay: Double = 0) {
        Task { @MainActor in
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            let now = Date.now
            bursts.removeAll { now.timeIntervalSince($0.start) > ConfettiPhysics.life }
            bursts.append(ConfettiPhysics.burst(count: big ? 120 : 85, origin: UnitPoint(x: 0.5, y: 0.2)))
            if big {
                bursts.append(ConfettiPhysics.burst(count: 70, origin: UnitPoint(x: 0, y: 0.95), direction: -60, spread: 22, speed: 600...1000))
                bursts.append(ConfettiPhysics.burst(count: 70, origin: UnitPoint(x: 1, y: 0.95), direction: -120, spread: 22, speed: 600...1000))
            }
            let moment = Moment(title: title, subtitle: subtitle, icon: icon, big: big)
            withAnimation(Motion.bouncy) { banner = moment }
            Haptics.celebrate()
            ReviewPrompt.shared.happyMoment(after: big ? 5.2 : 4.2)
            try? await Task.sleep(for: .seconds(big ? 4.4 : 3.4))
            if banner?.id == moment.id { withAnimation(Motion.gentle) { banner = nil } }
            try? await Task.sleep(for: .seconds(0.5))
            let later = Date.now
            bursts.removeAll { later.timeIntervalSince($0.start) > ConfettiPhysics.life }
        }
    }

    func dismiss() {
        withAnimation(Motion.gentle) { banner = nil }
    }
}

struct CelebrationOverlay: View {
    @State private var celebrations = Celebrations.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            if !reduceMotion {
                TimelineView(.animation(minimumInterval: nil, paused: celebrations.bursts.isEmpty)) { timeline in
                    let now = timeline.date
                    let bursts = celebrations.bursts
                    Canvas { context, size in
                        for burst in bursts {
                            ConfettiPhysics.draw(burst, in: &context, size: size, now: now)
                        }
                    }
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
            if let moment = celebrations.banner {
                CelebrationBanner(moment: moment)
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .transition(.asymmetric(
                        insertion: .move(edge: .top).combined(with: .scale(scale: 0.7, anchor: .top)).combined(with: .opacity),
                        removal: .move(edge: .top).combined(with: .opacity)))
                    .onTapGesture { celebrations.dismiss() }
                    .id(moment.id)
            }
        }
    }
}

private struct CelebrationBanner: View {
    let moment: Celebrations.Moment
    @State private var draw = 0
    @State private var glow = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Palette.clay.opacity(glow ? 0.22 : 0.08))
                    .frame(width: 58, height: 58)
                    .scaleEffect(glow ? 1.12 : 0.9)
                IconBlob(icon: moment.icon, tint: Palette.clay, size: 48, drawTrigger: draw)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(moment.title)
                    .font(.serif(.headline))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(moment.subtitle)
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.regularMaterial)
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Palette.clay.opacity(0.25), lineWidth: 1))
                .shadow(color: Palette.clay.opacity(0.25), radius: 24, y: 10)
        }
        .frame(maxWidth: 520)
        .onAppear {
            draw += 1
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { glow = true }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}
