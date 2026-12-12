import SwiftUI

/// The opening of the storybook. On a cold launch:
///  1. watercolour washes bloom across the paper, like ink on wet paper;
///  2. the watercolour dawn is already up, the twin of the launch screen, so iOS hands over invisibly;
///  3. the meter ring draws itself while the honey dot rides its tip and lands with a soft tap;
///  4. the sleeping baby appears, its eyes and smile drawn in, its curl last, then it takes a breath;
///  5. "BabyMeter" writes itself letter by letter over "Every baby is a story";
///  6. the dawn spreads to fill the screen and the app shows through, as if the book opened.
/// Tap anywhere to skip. With Reduce Motion it is a short, still crossfade.
struct SplashView: View {
    /// Called once the splash is on screen: the app builds behind it while it plays.
    var onReady: () -> Void = {}
    var onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bloom = false
    @State private var ring: CGFloat = 0
    @State private var face = false
    @State private var eyes: CGFloat = 0
    @State private var curl: CGFloat = 0
    @State private var breathe = false
    @State private var word = false
    @State private var opening = false
    @State private var finished = false

    private let markSize: CGFloat = 172

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let reach = hypot(geo.size.width, geo.size.height) / markSize * 1.25
            ZStack {
                Palette.linen
                WatercolorWash(blobs: [
                    .init(color: Palette.washPeach, x: 0.88, y: 0.12, width: w * 1.0, height: w * 0.8, seed: 101, opacity: 0.62),
                    .init(color: Palette.washLilac, x: 0.08, y: 0.36, width: w * 0.8, height: w * 0.66, seed: 103, opacity: 0.42),
                    .init(color: Palette.washSky, x: 0.18, y: 0.9, width: w * 0.95, height: w * 0.72, seed: 107, opacity: 0.42),
                    .init(color: Palette.washHoney, x: 0.95, y: 0.74, width: w * 0.7, height: w * 0.55, seed: 109, opacity: 0.36),
                ])
                .scaleEffect(bloom ? 1 : 0.72)
                .opacity(bloom ? 1 : 0)

                // The dawn sits exactly at the centre of the screen, like the launch screen's image.
                ZStack {
                    DawnDisc()
                        .scaleEffect(opening ? reach : 1)
                        .opacity(opening ? 0 : 1)
                    mark
                        .opacity(opening ? 0 : 1)
                        .scaleEffect(opening ? 1.15 : 1)
                }
                .frame(width: markSize, height: markSize)

                VStack(spacing: 6) {
                    wordmark
                    Text(tr("Every baby is a story", "كل طفل حكاية"))
                        .font(.serif(.title3, weight: .medium))
                        .foregroundStyle(Palette.inkSoft)
                        .opacity(word ? 1 : 0)
                        .offset(y: word ? 0 : 8)
                        .animation(.easeOut(duration: 0.5).delay(0.25), value: word)
                }
                .opacity(opening ? 0 : 1)
                .offset(y: markSize / 2 + 76)
            }
            .opacity(finished ? 0 : 1)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { open() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("BabyMeter")
        .task { await play() }
    }

    // MARK: The mark: ring, honey dot, sleeping baby

    private var mark: some View {
        let k = markSize / 1024
        return ZStack {
            MeterArc(progress: ring)
                .stroke(Self.cream, style: StrokeStyle(lineWidth: 60 * k, lineCap: .round))
            MeterDot(progress: ring, radius: 50)
                .fill(Color(hex: 0xF7D27F))
                .opacity(ring > 0.02 ? 1 : 0)
            MeterDot(progress: ring, radius: 13, nudge: -14)
                .fill(Color(hex: 0xFFF3D1))
                .opacity(ring > 0.6 ? 1 : 0)

            ZStack {
                FaceShape(shade: true).fill(Color(hex: 0xF6E4D8))
                FaceShape(shade: false).fill(Self.cream)
                BabyCurl().trim(from: 0, to: curl)
                    .stroke(Self.cream, style: StrokeStyle(lineWidth: 28 * k, lineCap: .round, lineJoin: .round))
                FeatureShape(feature: .eyes).trim(from: 0, to: eyes)
                    .stroke(Self.ink, style: StrokeStyle(lineWidth: 18 * k, lineCap: .round))
                FeatureShape(feature: .smile).trim(from: 0, to: eyes)
                    .stroke(Self.ink, style: StrokeStyle(lineWidth: 15 * k, lineCap: .round))
                FeatureShape(feature: .cheeks)
                    .fill(Color(hex: 0xF4A189))
                    .opacity(eyes)
            }
            .scaleEffect(face ? (breathe ? 1.045 : 1) : 0.2, anchor: UnitPoint(x: 0.5, y: 534.0 / 1024))
            .opacity(face ? 1 : 0)
        }
    }

    private static let cream = Color(hex: 0xFFF8F0)
    private static let ink = Color(hex: 0x2B3556)

    private var wordmark: some View {
        let letters = Array("BabyMeter")
        return HStack(spacing: 0) {
            ForEach(letters.indices, id: \.self) { i in
                Text(String(letters[i]))
                    .opacity(word ? 1 : 0)
                    .offset(y: word ? 0 : 14)
                    .animation(.spring(response: 0.42, dampingFraction: 0.7).delay(Double(i) * 0.035), value: word)
            }
        }
        .font(.serifSize(40, weight: .bold))
        .foregroundStyle(Palette.ink)
        .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: Timeline

    @MainActor
    private func play() async {
        // First frame is the launch screen's twin. Let the app build behind it now, while
        // nothing moves, so any work on the main thread can't make the animation stutter.
        try? await Task.sleep(for: .seconds(0.05))
        onReady()
        try? await Task.sleep(for: .seconds(0.12))
        if reduceMotion {
            bloom = true; ring = 1; face = true; eyes = 1; curl = 1; word = true
            try? await Task.sleep(for: .seconds(0.8))
            open()
            return
        }
        withAnimation(.easeOut(duration: 0.9)) { bloom = true }
        withAnimation(.timingCurve(0.35, 0, 0.15, 1, duration: 0.8)) { ring = 1 }
        try? await Task.sleep(for: .seconds(0.25))
        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { face = true }
        try? await Task.sleep(for: .seconds(0.35))
        withAnimation(.easeOut(duration: 0.35)) { eyes = 1 }
        Haptics.tap(.soft)
        withAnimation(.easeOut(duration: 0.45).delay(0.1)) { curl = 1 }
        word = true
        try? await Task.sleep(for: .seconds(0.3))
        withAnimation(.easeInOut(duration: 0.55)) { breathe = true }
        try? await Task.sleep(for: .seconds(0.55))
        open()
    }

    private func open() {
        guard !opening else { return }
        withAnimation(.easeIn(duration: 0.55)) { opening = true }
        withAnimation(.easeIn(duration: 0.4).delay(0.2)) { finished = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62) { onFinish() }
    }
}

// MARK: - Shapes (drawn in the icon's 1024-point space, scaled to the frame)

private func unit(_ x: CGFloat, _ y: CGFloat, in rect: CGRect) -> CGPoint {
    CGPoint(x: rect.minX + x / 1024 * rect.width, y: rect.minY + y / 1024 * rect.height)
}

/// The meter ring: from the upper left, around the bottom, up to the upper right (290°),
/// leaving an even gap at the top. Same geometry as the vector app icon.
private struct MeterArc: Shape {
    var progress: CGFloat
    var animatableData: CGFloat { get { progress } set { progress = newValue } }

    static let start: Double = 235   // degrees, upper left
    static let sweep: Double = 290

    static func point(_ t: CGFloat, in rect: CGRect) -> CGPoint {
        let angle = (start - sweep * Double(t)) * .pi / 180
        let r = 318.0
        return unit(512 + CGFloat(cos(angle) * r), 512 + CGFloat(sin(angle) * r), in: rect)
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard progress > 0 else { return path }
        let steps = 120
        path.move(to: Self.point(0, in: rect))
        for i in 1...steps { path.addLine(to: Self.point(progress * CGFloat(i) / CGFloat(steps), in: rect)) }
        return path
    }
}

/// The honey dot riding the tip of the ring (and its little highlight), landing at the upper right.
private struct MeterDot: Shape {
    var progress: CGFloat
    var radius: CGFloat
    var nudge: CGFloat = 0
    var animatableData: CGFloat { get { progress } set { progress = newValue } }

    func path(in rect: CGRect) -> Path {
        let tip = MeterArc.point(max(progress, 0.001), in: rect)
        let k = rect.width / 1024
        let c = CGPoint(x: tip.x + nudge * k, y: tip.y + nudge * k)
        let r = radius * k
        return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }
}

/// The face: a disc, and (for `shade`) the whole disc under a lighter disc nudged up-left,
/// which leaves a crisp crescent of shade on the lower right.
private struct FaceShape: Shape {
    let shade: Bool

    func path(in rect: CGRect) -> Path {
        let k = rect.width / 1024
        let r = 176 * k
        let face = Path(ellipseIn: CGRect(x: unit(512, 534, in: rect).x - r, y: unit(512, 534, in: rect).y - r, width: r * 2, height: r * 2))
        if shade { return face }
        let lit = Path(ellipseIn: CGRect(x: unit(496, 514, in: rect).x - r, y: unit(496, 514, in: rect).y - r, width: r * 2, height: r * 2))
        return face.intersection(lit)
    }
}

/// One soft curl of hair rising from the crown and turning back on itself.
private struct BabyCurl: Shape {
    func path(in rect: CGRect) -> Path {
        let top: CGFloat = 534 - 176
        var p = Path()
        p.move(to: unit(512, top + 6, in: rect))
        p.addCurve(to: unit(556, top - 64, in: rect), control1: unit(506, top - 40, in: rect), control2: unit(526, top - 70, in: rect))
        p.addCurve(to: unit(562, top - 18, in: rect), control1: unit(584, top - 58, in: rect), control2: unit(586, top - 22, in: rect))
        p.addCurve(to: unit(550, top - 40, in: rect), control1: unit(546, top - 15, in: rect), control2: unit(540, top - 32, in: rect))
        return p
    }
}

private enum BabyFeature { case eyes, smile, cheeks }

private struct FeatureShape: Shape {
    let feature: BabyFeature

    func path(in rect: CGRect) -> Path {
        let fy: CGFloat = 534
        var p = Path()
        switch feature {
        case .eyes:
            for ex: CGFloat in [450, 574] {
                p.move(to: unit(ex - 31, fy + 4, in: rect))
                p.addQuadCurve(to: unit(ex + 31, fy + 4, in: rect), control: unit(ex, fy + 32, in: rect))
            }
        case .smile:
            p.move(to: unit(490, fy + 84, in: rect))
            p.addQuadCurve(to: unit(534, fy + 84, in: rect), control: unit(512, fy + 102, in: rect))
        case .cheeks:
            let r = 25 / 1024 * rect.width
            for c in [unit(424, fy + 66, in: rect), unit(600, fy + 66, in: rect)] {
                p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
        }
        return p
    }
}

/// The dawn behind the mark: apricot through rose to lilac, with a soft morning glow in the upper left.
/// Pure gradients, no blur, the same as the vector app icon and the launch screen.
private struct DawnDisc: View {
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(stops: [.init(color: Color(hex: 0xF7B391), location: 0),
                                                 .init(color: Color(hex: 0xEBA3B1), location: 0.52),
                                                 .init(color: Color(hex: 0xA897DD), location: 1)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(RadialGradient(stops: [.init(color: Color(hex: 0xFFE7D2).opacity(0.55), location: 0),
                                                 .init(color: Color(hex: 0xFFE7D2).opacity(0), location: 0.6)],
                                         center: UnitPoint(x: 0.3, y: 0.22), startRadius: 0, endRadius: 172 * 0.75))
        }
        .shadow(color: Color(hex: 0xA897DD).opacity(0.35), radius: 22, y: 12)
    }
}

private extension Color {
    init(hex: UInt32) { self = Color(UIColor(hex: hex)) }
}
