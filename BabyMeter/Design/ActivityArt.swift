import SwiftUI

extension EnvironmentValues {
    /// False for a tab page that is kept alive behind the one being shown, so its
    /// looping animations can rest.
    @Entry var pageIsActive: Bool = true
}

/// A small looping illustration for each kind of play activity.
/// Drawn with SF Symbols and shapes, so it stays sharp at any size and follows the app palette.
/// With Reduce Motion on, it shows a still frame.
struct ActivityArt: View {
    let motif: PlayActivity.Motif
    var size: CGFloat = 96
    var tint: Color = Palette.sage
    var soft: Color = Palette.sageSoft

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageIsActive) private var pageIsActive
    @State private var onScreen = false

    /// Only animates while it can be seen: not on a tab in the background, not scrolled away.
    private var still: Bool { reduceMotion || !pageIsActive || !onScreen }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { context in
            let t = reduceMotion ? 0.8 : context.date.timeIntervalSinceReferenceDate
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(LinearGradient(colors: [soft, soft.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                scene(t)
                    .frame(width: size, height: size)
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
        }
        .onScrollVisibilityChange(threshold: 0.2) { onScreen = $0 }
        .onDisappear { onScreen = false }
        .accessibilityHidden(true)
    }

    // MARK: Helpers

    /// 0…1 repeating every `period` seconds.
    private func phase(_ t: Double, _ period: Double, offset: Double = 0) -> CGFloat {
        let v = (t + offset).truncatingRemainder(dividingBy: period) / period
        return CGFloat(v < 0 ? v + 1 : v)
    }

    /// Smooth -1…1 wave.
    private func wave(_ t: Double, _ period: Double, offset: Double = 0) -> CGFloat {
        CGFloat(sin((t + offset) / period * 2 * .pi))
    }

    private func symbol(_ name: String, _ scale: CGFloat, _ color: Color? = nil) -> some View {
        Image(systemName: name)
            .font(.system(size: size * scale, weight: .medium))
            .foregroundStyle(color ?? tint)
    }

    private var s: CGFloat { size }

    // MARK: Scenes

    @ViewBuilder
    private func scene(_ t: Double) -> some View {
        switch motif {
        case .talk:
            let p = phase(t, 2.4)
            ZStack {
                symbol("bubble.left.fill", 0.34)
                    .scaleEffect(p < 0.5 ? 1 + 0.12 * sin(p * 2 * .pi) : 1)
                    .offset(x: -s * 0.14, y: -s * 0.1)
                symbol("bubble.right.fill", 0.3, Palette.clay)
                    .scaleEffect(p >= 0.5 ? 1 + 0.12 * sin((p - 0.5) * 2 * .pi) : 1)
                    .offset(x: s * 0.16, y: s * 0.13)
                HStack(spacing: s * 0.03) {
                    ForEach(0..<3) { i in
                        Circle().fill(.white).frame(width: s * 0.045)
                            .opacity(0.4 + 0.6 * max(0, wave(t, 0.9, offset: Double(i) * 0.15)))
                    }
                }
                .offset(x: -s * 0.14, y: -s * 0.12)
            }

        case .tummy:
            let lift = max(0, wave(t, 2.2))
            ZStack {
                Capsule().fill(tint.opacity(0.25)).frame(width: s * 0.78, height: s * 0.08).offset(y: s * 0.2)
                Capsule().fill(tint).frame(width: s * 0.4, height: s * 0.16).offset(x: s * 0.06, y: s * 0.1)
                Circle().fill(Palette.clay).frame(width: s * 0.2)
                    .offset(x: -s * 0.2, y: s * 0.06 - lift * s * 0.09)
                symbol("star.fill", 0.1, Palette.butter)
                    .offset(x: -s * 0.24, y: -s * 0.26)
                    .opacity(lift)
                    .scaleEffect(0.7 + lift * 0.4)
            }

        case .track:
            let x = wave(t, 2.6)
            ZStack {
                symbol("bell.fill", 0.2, Palette.butter)
                    .rotationEffect(.degrees(wave(t, 0.4) * 18))
                    .offset(x: x * s * 0.26, y: -s * 0.18 - abs(x) * s * 0.04)
                HStack(spacing: s * 0.08) {
                    ForEach(0..<2) { _ in
                        ZStack {
                            Circle().fill(.white).frame(width: s * 0.2)
                            Circle().fill(Palette.ink).frame(width: s * 0.08).offset(x: x * s * 0.04)
                        }
                    }
                }
                .offset(y: s * 0.14)
            }

        case .reach:
            let p = phase(t, 2.4)
            let r = p < 0.6 ? p / 0.6 : 1 - (p - 0.6) / 0.4
            ZStack {
                symbol("star.fill", 0.2, Palette.butter)
                    .rotationEffect(.degrees(wave(t, 1.2) * 12))
                    .offset(x: s * 0.16, y: -s * 0.2)
                symbol("hand.raised.fill", 0.3, Palette.clay)
                    .rotationEffect(.degrees(25))
                    .offset(x: -s * 0.14 + r * s * 0.12, y: s * 0.18 - r * s * 0.18)
            }

        case .mirror:
            let p = phase(t, 2.8)
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.18).fill(.white).frame(width: s * 0.56, height: s * 0.66)
                RoundedRectangle(cornerRadius: s * 0.18).strokeBorder(Palette.butter, lineWidth: s * 0.04).frame(width: s * 0.56, height: s * 0.66)
                symbol("face.smiling.inverse", 0.3).scaleEffect(1 + 0.06 * wave(t, 1.4))
                Rectangle().fill(.white.opacity(0.7)).frame(width: s * 0.08, height: s * 0.9)
                    .rotationEffect(.degrees(25))
                    .offset(x: -s * 0.5 + p * s)
                    .mask(RoundedRectangle(cornerRadius: s * 0.18).frame(width: s * 0.56, height: s * 0.66))
            }

        case .peekaboo:
            let open = max(0, min(1, wave(t, 2.6) * 1.6 + 0.3))
            ZStack {
                symbol("face.smiling.inverse", 0.42, Palette.butter)
                symbol("hand.raised.fill", 0.26, Palette.clay)
                    .offset(x: -s * (0.08 + open * 0.2), y: s * 0.02)
                    .rotationEffect(.degrees(-open * 15))
                symbol("hand.raised.fill", 0.26, Palette.clay)
                    .scaleEffect(x: -1, y: 1)
                    .offset(x: s * (0.08 + open * 0.2), y: s * 0.02)
                    .rotationEffect(.degrees(open * 15))
            }

        case .book:
            let p = phase(t, 3)
            let flip = p < 0.5 ? p * 2 : 1
            ZStack {
                HStack(spacing: s * 0.01) {
                    RoundedRectangle(cornerRadius: 4).fill(.white).frame(width: s * 0.3, height: s * 0.42)
                    RoundedRectangle(cornerRadius: 4).fill(.white).frame(width: s * 0.3, height: s * 0.42)
                }
                symbol("pawprint.fill", 0.12, Palette.butter).offset(x: s * 0.16)
                RoundedRectangle(cornerRadius: 4).fill(Palette.claySoft)
                    .frame(width: s * 0.3, height: s * 0.42)
                    .rotation3DEffect(.degrees(-flip * 180), axis: (0, 1, 0), anchor: .leading, perspective: 0.6)
                    .offset(x: s * 0.155)
                symbol("hand.point.up.left.fill", 0.18, Palette.clay)
                    .offset(x: s * 0.24, y: s * 0.24 + CGFloat(max(0, wave(t, 0.8))) * s * 0.03)
            }

        case .blocks:
            let p = phase(t, 3.2)
            ZStack {
                ForEach(0..<3) { i in
                    let start = CGFloat(i) * 0.18
                    let land = max(0, min(1, (p - start) / 0.16))
                    let topple: CGFloat = p > 0.8 ? (p - 0.8) / 0.2 : 0
                    RoundedRectangle(cornerRadius: s * 0.04)
                        .fill([Palette.clay, Palette.sky, Palette.butter][i])
                        .frame(width: s * 0.2, height: s * 0.2)
                        .offset(x: CGFloat(topple) * s * 0.1 * CGFloat(i + 1),
                                y: s * 0.24 - CGFloat(i) * s * 0.205 - (1 - land) * s * 0.5)
                        .rotationEffect(.degrees(Double(topple) * 20 * Double(i + 1)))
                        .opacity(land)
                }
            }

        case .ball:
            let p = phase(t, 2.4)
            let x = (p - 0.5) * 0.7
            let bounce = abs(sin(p * 3 * .pi))
            ZStack {
                Ellipse().fill(Palette.ink.opacity(0.12)).frame(width: s * 0.22 * (1.2 - bounce * 0.4), height: s * 0.05)
                    .offset(x: x * s, y: s * 0.28)
                ZStack {
                    Circle().fill(Palette.clay)
                    Circle().trim(from: 0.1, to: 0.4).stroke(.white, lineWidth: s * 0.025)
                    Circle().trim(from: 0.6, to: 0.9).stroke(Palette.butter, lineWidth: s * 0.025)
                }
                .frame(width: s * 0.24)
                .rotationEffect(.degrees(p * 720))
                .offset(x: x * s, y: s * 0.16 - bounce * s * 0.26)
            }

        case .wave:
            symbol("hand.wave.fill", 0.42, Palette.butter)
                .rotationEffect(.degrees(wave(t, 0.7) * 20), anchor: .bottom)

        case .music:
            ZStack {
                ForEach(0..<3) { i in
                    let p = phase(t, 2.4, offset: Double(i) * 0.8)
                    symbol(i == 1 ? "music.note" : "music.quarternote.3", 0.2, [tint, Palette.clay, Palette.sky][i])
                        .offset(x: CGFloat(i - 1) * s * 0.22 + CGFloat(wave(t, 1.2, offset: Double(i))) * s * 0.04,
                                y: s * 0.28 - CGFloat(p) * s * 0.56)
                        .opacity(p < 0.8 ? 1 : (1 - p) / 0.2)
                }
            }

        case .hide:
            let p = phase(t, 3)
            let lift: CGFloat = p < 0.35 ? 0 : (p < 0.65 ? (p - 0.35) / 0.3 : (p < 0.85 ? 1 : 1 - (p - 0.85) / 0.15))
            let lidOpacity: Double = 1.0 - Double(lift) * 0.15
            ZStack {
                symbol("teddybear.fill", 0.3, Palette.butter).offset(y: s * 0.08)
                RoundedRectangle(cornerRadius: s * 0.1).fill(Palette.sky)
                    .frame(width: s * 0.56, height: s * 0.36)
                    .rotationEffect(.degrees(-lift * 18), anchor: .bottomLeading)
                    .offset(x: lift * s * 0.12, y: s * 0.1 - lift * s * 0.24)
                    .opacity(lidOpacity)
                symbol("sparkles", 0.14, Palette.clay).offset(x: s * 0.22, y: -s * 0.16).opacity(lift)
            }

        case .food:
            ZStack {
                ForEach(0..<3) { i in
                    let p = phase(t, 1.8, offset: Double(i) * 0.6)
                    Circle().fill([Palette.butter, Palette.sage, Palette.clay][i]).frame(width: s * 0.08)
                        .offset(x: CGFloat(i - 1) * s * 0.1, y: -CGFloat(sin(p * .pi)) * s * 0.28)
                }
                Path { path in
                    path.addArc(center: CGPoint(x: s * 0.5, y: s * 0.52), radius: s * 0.24, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                    path.closeSubpath()
                }
                .fill(.white)
                Capsule().fill(.white).frame(width: s * 0.56, height: s * 0.04).offset(y: s * 0.02)
            }

        case .draw:
            let p = phase(t, 2.8)
            let squiggle = Path { path in
                path.move(to: CGPoint(x: s * 0.2, y: s * 0.6))
                path.addCurve(to: CGPoint(x: s * 0.5, y: s * 0.45), control1: CGPoint(x: s * 0.28, y: s * 0.3), control2: CGPoint(x: s * 0.4, y: s * 0.75))
                path.addCurve(to: CGPoint(x: s * 0.8, y: s * 0.4), control1: CGPoint(x: s * 0.6, y: s * 0.2), control2: CGPoint(x: s * 0.72, y: s * 0.65))
            }
            ZStack {
                RoundedRectangle(cornerRadius: 6).fill(.white).frame(width: s * 0.72, height: s * 0.56)
                squiggle.trim(from: 0, to: min(1, p * 1.25)).stroke(Palette.clay, style: StrokeStyle(lineWidth: s * 0.035, lineCap: .round))
                symbol("pencil", 0.2, Palette.ink)
                    .offset(x: (min(1, p * 1.25) - 0.5) * s * 0.6 + s * 0.06, y: -s * 0.06 + CGFloat(wave(t, 0.5)) * s * 0.03)
            }

        case .jump:
            let p = phase(t, 1.2)
            let h = sin(p * .pi)
            ZStack {
                Ellipse().fill(Palette.ink.opacity(0.12)).frame(width: s * 0.3 * (1 - h * 0.4), height: s * 0.05).offset(y: s * 0.32)
                symbol("figure.child", 0.42, Palette.clay)
                    .scaleEffect(x: 1, y: h < 0.1 ? 0.92 : 1, anchor: .bottom)
                    .offset(y: s * 0.04 - CGFloat(h) * s * 0.16)
            }

        case .helper:
            let x = wave(t, 2.4)
            ZStack {
                symbol("hand.raised.fill", 0.24, Palette.clay).offset(x: -s * 0.26, y: s * 0.12).rotationEffect(.degrees(-10))
                symbol("hand.raised.fill", 0.24, Palette.sky).scaleEffect(x: -1, y: 1).offset(x: s * 0.26, y: s * 0.12)
                symbol("cup.and.saucer.fill", 0.2, Palette.butter)
                    .offset(x: x * s * 0.2, y: -s * 0.08 - CGFloat(1 - abs(x)) * s * 0.08)
            }

        case .bath:
            ZStack {
                symbol("bathtub.fill", 0.42)
                    .offset(y: s * 0.1)
                ForEach(0..<4) { i in
                    let p = phase(t, 2.2, offset: Double(i) * 0.55)
                    Circle().strokeBorder(Palette.sky, lineWidth: 1.5).frame(width: s * (0.06 + 0.02 * CGFloat(i % 2)))
                        .offset(x: CGFloat(i - 2) * s * 0.1 + CGFloat(wave(t, 1, offset: Double(i))) * s * 0.03,
                                y: -CGFloat(p) * s * 0.36)
                        .opacity(1 - p)
                }
            }

        case .walk:
            let p = phase(t, 3)
            ZStack {
                ForEach(0..<4) { i in
                    Capsule().fill(tint.opacity(0.35)).frame(width: s * 0.05, height: s * 0.08)
                        .offset(x: -s * 0.3 + CGFloat(i) * s * 0.14, y: s * 0.3 + (i % 2 == 0 ? -s * 0.02 : s * 0.02))
                        .opacity(CGFloat(i) / 4 < p ? 1 : 0.15)
                }
                symbol("figure.walk", 0.36, Palette.clay)
                    .offset(x: -s * 0.24 + CGFloat(p) * s * 0.48, y: CGFloat(abs(wave(t, 0.5))) * -s * 0.02)
            }

        case .colors:
            ZStack {
                ForEach(0..<3) { i in
                    let a = (t / 3 + Double(i) / 3) * 2 * .pi
                    Circle().fill([Palette.clay, Palette.sky, Palette.butter][i])
                        .frame(width: s * 0.2)
                        .offset(x: CGFloat(cos(a)) * s * 0.18, y: CGFloat(sin(a)) * s * 0.18)
                }
                Circle().fill(.white).frame(width: s * 0.14)
            }

        case .dress:
            ZStack {
                Capsule().fill(Palette.ink.opacity(0.25)).frame(width: s * 0.5, height: s * 0.025).offset(y: -s * 0.28)
                symbol("tshirt.fill", 0.38, Palette.clay)
                    .rotationEffect(.degrees(wave(t, 1.6) * 8), anchor: .top)
                    .offset(y: s * 0.02)
                symbol("star.fill", 0.1, Palette.butter)
                    .offset(x: s * 0.24, y: -s * 0.18)
                    .scaleEffect(0.8 + 0.3 * max(0, wave(t, 1.6)))
            }
        }
    }
}

extension PlayActivity.Area {
    var colors: (tint: Color, soft: Color) {
        switch self {
        case .talk: (Palette.sky, Palette.skySoft)
        case .move: (Palette.sage, Palette.sageSoft)
        case .senses: (Palette.butter, Palette.butterSoft)
        case .social: (Palette.clay, Palette.claySoft)
        case .think: (Palette.lilac, Palette.lilacSoft)
        }
    }
}
