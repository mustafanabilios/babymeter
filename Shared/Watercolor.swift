import SwiftUI
import UIKit

/// Soft watercolour washes, the signature of the "Hikaya" picture-book look.
///
/// Each wash is an irregular blob (a smooth curve through jittered points around an ellipse),
/// filled with a translucent colour, softened by a blur, with a slightly darker rim the way
/// pigment pools at the edge of a brush stroke. Blobs are seeded, so a screen always paints
/// the same picture.
struct WatercolorWash: View {
    struct Blob {
        var color: Color
        /// Centre as a fraction of the canvas.
        var x: CGFloat
        var y: CGFloat
        /// Size in points.
        var width: CGFloat
        var height: CGFloat
        var seed: UInt64
        var opacity: Double = 0.55
    }

    var blobs: [Blob]

    var body: some View {
        Canvas { context, size in
            for blob in blobs {
                let rect = CGRect(x: blob.x * size.width - blob.width / 2,
                                  y: blob.y * size.height - blob.height / 2,
                                  width: blob.width, height: blob.height)
                let path = Self.blobPath(in: rect, seed: blob.seed)
                var layer = context
                layer.addFilter(.blur(radius: min(blob.width, blob.height) * 0.05))
                layer.fill(path, with: .color(blob.color.opacity(blob.opacity)))
                layer.stroke(path, with: .color(blob.color.opacity(min(1, blob.opacity + 0.2))), lineWidth: 2)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func blobPath(in rect: CGRect, seed: UInt64) -> Path {
        var rng = SeededGenerator(seed: seed)
        let count = 9
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let start = Double.random(in: 0..<(2 * .pi), using: &rng)
        let points: [CGPoint] = (0..<count).map { i in
            let angle = start + Double(i) / Double(count) * 2 * .pi
            let r = CGFloat.random(in: 0.74...1.0, using: &rng)
            return CGPoint(x: centre.x + cos(angle) * rect.width / 2 * r,
                           y: centre.y + sin(angle) * rect.height / 2 * r)
        }
        var path = Path()
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        path.move(to: mid(points[count - 1], points[0]))
        for i in 0..<count {
            let next = points[(i + 1) % count]
            path.addQuadCurve(to: mid(points[i], next), control: points[i])
        }
        path.closeSubpath()
        return path
    }
}

/// Deterministic random numbers (SplitMix64) so washes never jump between renders.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// The page every screen sits on: warm paper (night-blue at night) with a few washes
/// bleeding in from the edges, like the margin of an illustrated book.
struct PaperBackground: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Palette.linen
                WatercolorWash(blobs: [
                    .init(color: Palette.washPeach, x: 0.92, y: 0.04, width: w * 0.95, height: w * 0.72, seed: 11, opacity: 0.62),
                    .init(color: Palette.washSky, x: 0.02, y: 0.42, width: w * 0.85, height: w * 0.7, seed: 23, opacity: 0.42),
                    .init(color: Palette.washHoney, x: 0.95, y: 0.78, width: w * 0.7, height: w * 0.55, seed: 37, opacity: 0.34),
                    .init(color: Palette.washLilac, x: 0.1, y: 0.98, width: w * 0.8, height: w * 0.6, seed: 41, opacity: 0.36),
                ])
            }
        }
        .ignoresSafeArea()
    }
}

/// A small corner of paper for widgets: two washes, no animation.
struct WidgetPaper: View {
    var body: some View {
        ZStack {
            Palette.linen
            WatercolorWash(blobs: [
                .init(color: Palette.washPeach, x: 0.95, y: 0.0, width: 190, height: 150, seed: 7, opacity: 0.6),
                .init(color: Palette.washSky, x: 0.0, y: 1.0, width: 170, height: 140, seed: 19, opacity: 0.45),
            ])
        }
    }
}
