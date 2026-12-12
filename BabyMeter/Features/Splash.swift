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
        ZStack {
            MeterArc(progress: ring)
                .stroke(Color(hex: 0xFFF7EE), style: StrokeStyle(lineWidth: markSize * 0.0625, lineCap: .round))
            MeterDot(progress: ring)
                .fill(Color(hex: 0xF5D88F))
                .opacity(ring > 0.02 ? 1 : 0)

            ZStack {
                Circle().fill(Color(hex: 0xFFF7EE))
                    .frame(width: markSize * 0.371, height: markSize * 0.371)
                    .offset(y: markSize * 0.027)
                BabyCurl().trim(from: 0, to: curl)
                    .stroke(Color(hex: 0xFFF7EE), style: StrokeStyle(lineWidth: markSize * 0.033, lineCap: .round))
                BabyFeature.eyes.shape.trim(from: 0, to: eyes)
                    .stroke(Color(hex: 0x22304F), style: StrokeStyle(lineWidth: markSize * 0.0195, lineCap: .round))
                BabyFeature.smile.shape.trim(from: 0, to: eyes)
                    .stroke(Color(hex: 0x22304F), style: StrokeStyle(lineWidth: markSize * 0.0156, lineCap: .round))
                BabyFeature.cheeks.shape
                    .fill(Color(hex: 0xF6A98C))
                    .opacity(eyes)
            }
            .scaleEffect(face ? (breathe ? 1.045 : 1) : 0.2)
            .opacity(face ? 1 : 0)
        }
    }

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

/// The meter ring: from the upper left, around the bottom, up to the upper right (290°).
private struct MeterArc: Shape {
    var progress: CGFloat
    var animatableData: CGFloat { get { progress } set { progress = newValue } }

    static let start: Double = 228   // degrees, upper left
    static let sweep: Double = 290

    static func point(_ t: CGFloat, in rect: CGRect) -> CGPoint {
        let angle = (start - sweep * Double(t)) * .pi / 180
        let r = 330.0
        return unit(512 + CGFloat(cos(angle) * r), 512 + CGFloat(sin(angle) * r), in: rect)
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard progress > 0 else { return path }
        let steps = 90
        path.move(to: Self.point(0, in: rect))
        for i in 1...steps { path.addLine(to: Self.point(progress * CGFloat(i) / CGFloat(steps), in: rect)) }
        return path
    }
}

/// The honey dot riding the tip of the ring, landing at the upper right.
private struct MeterDot: Shape {
    var progress: CGFloat
    var animatableData: CGFloat { get { progress } set { progress = newValue } }

    func path(in rect: CGRect) -> Path {
        let c = MeterArc.point(max(progress, 0.001), in: rect)
        let r = 54 / 1024 * rect.width
        return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }
}

private struct BabyCurl: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: unit(498, 366, in: rect))
        p.addCurve(to: unit(560, 338, in: rect), control1: unit(486, 312, in: rect), control2: unit(552, 296, in: rect))
        return p
    }
}

private enum BabyFeature {
    case eyes, smile, cheeks

    var shape: FeatureShape { FeatureShape(feature: self) }
}

private struct FeatureShape: Shape {
    let feature: BabyFeature

    func path(in rect: CGRect) -> Path {
        var p = Path()
        switch feature {
        case .eyes:
            p.move(to: unit(430, 540, in: rect))
            p.addQuadCurve(to: unit(490, 540, in: rect), control: unit(460, 566, in: rect))
            p.move(to: unit(534, 540, in: rect))
            p.addQuadCurve(to: unit(594, 540, in: rect), control: unit(564, 566, in: rect))
        case .smile:
            p.move(to: unit(488, 625, in: rect))
            p.addQuadCurve(to: unit(536, 625, in: rect), control: unit(512, 645, in: rect))
        case .cheeks:
            let r = 26 / 1024 * rect.width
            for c in [unit(420, 605, in: rect), unit(604, 605, in: rect)] {
                p.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
        }
        return p
    }
}

/// The watercolour dawn behind the mark: apricot through rose to lilac, with soft blooms.
private struct DawnDisc: View {
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(hex: 0xF7B596), Color(hex: 0xE7A9B4), Color(hex: 0xA99BDE)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(Color(hex: 0xFFE2C8).opacity(0.55))
                .frame(width: 70, height: 70).blur(radius: 18).offset(x: -42, y: -48)
            Circle().fill(Color(hex: 0x8E86D6).opacity(0.35))
                .frame(width: 80, height: 80).blur(radius: 20).offset(x: 46, y: 50)
        }
        .clipShape(Circle())
        .shadow(color: Color(hex: 0xA99BDE).opacity(0.35), radius: 22, y: 12)
    }
}

private extension Color {
    init(hex: UInt32) { self = Color(UIColor(hex: hex)) }
}
