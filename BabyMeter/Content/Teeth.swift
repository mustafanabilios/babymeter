import SwiftUI

// The 20 baby teeth, when they usually come through, and where they sit on the chart.
// Timing follows the American Dental Association's primary-teeth eruption chart.

enum Jaw: String {
    case upper, lower
}

/// The baby's own side. On the chart (as you look at your baby) their right is on your left.
enum MouthSide: String {
    case right, left
}

enum ToothKind: String, CaseIterable {
    case central, lateral, canine, firstMolar, secondMolar

    /// Plain names, no dental vocabulary needed.
    var name: LText {
        switch self {
        case .central: return LText("Middle front tooth", "السن الأمامي الأوسط")
        case .lateral: return LText("Side front tooth", "السن الأمامي الجانبي")
        case .canine: return LText("Pointy tooth (canine)", "الناب")
        case .firstMolar: return LText("First back tooth (molar)", "الضرس الأول")
        case .secondMolar: return LText("Big back tooth (molar)", "الضرس الثاني")
        }
    }

    func usualMonths(_ jaw: Jaw) -> ClosedRange<Int> {
        switch (jaw, self) {
        case (.upper, .central): return 8...12
        case (.upper, .lateral): return 9...13
        case (.upper, .canine): return 16...22
        case (.upper, .firstMolar): return 13...19
        case (.upper, .secondMolar): return 25...33
        case (.lower, .central): return 6...10
        case (.lower, .lateral): return 10...16
        case (.lower, .canine): return 17...23
        case (.lower, .firstMolar): return 14...18
        case (.lower, .secondMolar): return 23...31
        }
    }

    /// Footprint on the chart: along the gum × across it, in chart points.
    func size(_ jaw: Jaw) -> CGSize {
        switch (jaw, self) {
        case (.upper, .central): return CGSize(width: 33, height: 27)
        case (.upper, .lateral): return CGSize(width: 27, height: 23)
        case (.upper, .canine): return CGSize(width: 27, height: 26)
        case (.upper, .firstMolar): return CGSize(width: 34, height: 32)
        case (.upper, .secondMolar): return CGSize(width: 38, height: 35)
        case (.lower, .central): return CGSize(width: 26, height: 22)
        case (.lower, .lateral): return CGSize(width: 27, height: 23)
        case (.lower, .canine): return CGSize(width: 27, height: 26)
        case (.lower, .firstMolar): return CGSize(width: 35, height: 32)
        case (.lower, .secondMolar): return CGSize(width: 39, height: 35)
        }
    }
}

struct PrimaryTooth: Identifiable, Hashable {
    /// Letters A–T, the way dentists label baby teeth.
    let id: String
    let jaw: Jaw
    let side: MouthSide
    let kind: ToothKind

    var months: ClosedRange<Int> { kind.usualMonths(jaw) }
    var name: String { kind.name.text }

    var place: String {
        let jawText = jaw == .upper ? tr("Top", "في الأعلى") : tr("Bottom", "في الأسفل")
        let sideText = side == .right ? tr("baby's right", "يمين الطفل") : tr("baby's left", "يسار الطفل")
        return "\(jawText) · \(sideText)"
    }

    var usualText: String {
        tr("Usually comes through at \(months.lowerBound)–\(months.upperBound) months",
           "يظهر عادةً بين \(months.lowerBound) و\(months.upperBound) شهرًا")
    }
}

enum TeethCatalog {
    static let all: [PrimaryTooth] = {
        let backToFront: [ToothKind] = [.secondMolar, .firstMolar, .canine, .lateral, .central]
        let upper = "ABCDEFGHIJ".map(String.init)
        let lower = "KLMNOPQRST".map(String.init)
        var list: [PrimaryTooth] = []
        // A–E upper right (back → front), F–J upper left (front → back),
        // K–O lower left (back → front), P–T lower right (front → back).
        for (i, kind) in backToFront.enumerated() { list.append(PrimaryTooth(id: upper[i], jaw: .upper, side: .right, kind: kind)) }
        for (i, kind) in backToFront.reversed().enumerated() { list.append(PrimaryTooth(id: upper[5 + i], jaw: .upper, side: .left, kind: kind)) }
        for (i, kind) in backToFront.enumerated() { list.append(PrimaryTooth(id: lower[i], jaw: .lower, side: .left, kind: kind)) }
        for (i, kind) in backToFront.reversed().enumerated() { list.append(PrimaryTooth(id: lower[5 + i], jaw: .lower, side: .right, kind: kind)) }
        return list
    }()

    static func tooth(_ id: String) -> PrimaryTooth? { all.first { $0.id == id } }

    /// The teeth most likely to come through next: the earliest-due ones still waiting,
    /// once the baby is within a couple of months of their usual window.
    static func likelyNext(erupted: Set<String>, ageMonths: Double, limit: Int = 4) -> [PrimaryTooth] {
        let waiting = all.filter { !erupted.contains($0.id) }.sorted {
            ($0.months.lowerBound, $0.months.upperBound, $0.id) < ($1.months.lowerBound, $1.months.upperBound, $1.id)
        }
        return Array(waiting.filter { Double($0.months.lowerBound) <= ageMonths + 2 }.prefix(limit))
    }
}

// MARK: - Chart geometry

struct ToothPlacement {
    let center: CGPoint
    /// Rotation that turns the tooth's outer edge toward the lips.
    let angle: Double
    let size: CGSize
}

/// Two U-shaped gums (round at the front, straight at the sides), teeth spaced evenly along them.
/// Everything is laid out once on a 360 × 380 canvas and scaled to fit.
enum TeethLayout {
    static let canvas = CGSize(width: 360, height: 380)
    static let gumWidth: CGFloat = 46
    private static let gap: CGFloat = 4

    private struct Arch {
        let jaw: Jaw
        let frontY: CGFloat
        let a: CGFloat     // half width
        let b: CGFloat     // depth of the rounded front
        let side: CGFloat  // length of the straight sides
        var sign: CGFloat { jaw == .upper ? 1 : -1 }
    }

    private static let arches = [
        Arch(jaw: .upper, frontY: 30, a: 100, b: 70, side: 60),
        Arch(jaw: .lower, frontY: 350, a: 94, b: 66, side: 60),
    ]

    static let labelPositions: [Jaw: CGPoint] = [.upper: CGPoint(x: 180, y: 112), .lower: CGPoint(x: 180, y: 270)]

    private static let computed: (placements: [String: ToothPlacement], gums: [Path]) = {
        var placements: [String: ToothPlacement] = [:]
        var gums: [Path] = []
        let cx = canvas.width / 2
        let frontToBack: [ToothKind] = [.central, .lateral, .canine, .firstMolar, .secondMolar]
        for arch in arches {
            // The right half of the arch (as you look at it), from the front centre outward.
            var points: [CGPoint] = []
            let steps = 240
            for i in 0...steps {
                let t = Double.pi / 2 * Double(i) / Double(steps)
                points.append(CGPoint(x: cx + arch.a * CGFloat(sin(t)), y: arch.frontY + arch.sign * arch.b * CGFloat(1 - cos(t))))
            }
            for i in 1...40 {
                points.append(CGPoint(x: cx + arch.a, y: arch.frontY + arch.sign * (arch.b + arch.side * CGFloat(i) / 40)))
            }
            var lengths: [CGFloat] = [0]
            for i in 1..<points.count { lengths.append(lengths[i - 1] + hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)) }

            func sample(_ s: CGFloat) -> (CGPoint, CGVector) {
                for i in 1..<points.count where lengths[i] >= s {
                    let f = (s - lengths[i - 1]) / max(lengths[i] - lengths[i - 1], 0.0001)
                    let p = CGPoint(x: points[i - 1].x + (points[i].x - points[i - 1].x) * f,
                                    y: points[i - 1].y + (points[i].y - points[i - 1].y) * f)
                    return (p, CGVector(dx: points[i].x - points[i - 1].x, dy: points[i].y - points[i - 1].y))
                }
                let n = points.count
                return (points[n - 1], CGVector(dx: points[n - 1].x - points[n - 2].x, dy: points[n - 1].y - points[n - 2].y))
            }

            var s = gap / 2
            var lastCenter: CGFloat = 0
            for kind in frontToBack {
                let size = kind.size(arch.jaw)
                s += size.width / 2
                let (p, tangent) = sample(s)
                let length = max(hypot(tangent.dx, tangent.dy), 0.0001)
                let tx = tangent.dx / length, ty = tangent.dy / length
                // Outward normal: up/out for the top jaw, down/out for the bottom one.
                let (nx, ny) = arch.jaw == .upper ? (ty, -tx) : (-ty, tx)
                let angle = atan2(Double(nx), Double(-ny))
                // Your right on the chart is the baby's left.
                let viewerRight = PrimaryTooth.Key(jaw: arch.jaw, side: .left, kind: kind)
                let viewerLeft = PrimaryTooth.Key(jaw: arch.jaw, side: .right, kind: kind)
                if let id = viewerRight.id {
                    placements[id] = ToothPlacement(center: p, angle: angle, size: size)
                }
                if let id = viewerLeft.id {
                    placements[id] = ToothPlacement(center: CGPoint(x: 2 * cx - p.x, y: p.y), angle: -angle, size: size)
                }
                lastCenter = s
                s += size.width / 2 + gap
            }

            // Gum centre line from one back molar, round the front, to the other.
            let right = zip(points, lengths).filter { $0.1 <= lastCenter + 2 }.map(\.0)
            var gum = Path()
            let left = right.reversed().map { CGPoint(x: 2 * cx - $0.x, y: $0.y) }
            gum.addLines(left + right.dropFirst())
            gums.append(gum)
        }
        return (placements, gums)
    }()

    static var placements: [String: ToothPlacement] { computed.placements }
    static var gums: [Path] { computed.gums }
}

extension PrimaryTooth {
    struct Key {
        let jaw: Jaw
        let side: MouthSide
        let kind: ToothKind
        var id: String? { TeethCatalog.all.first { $0.jaw == jaw && $0.side == side && $0.kind == kind }?.id }
    }
}

// MARK: - Shapes

/// A tooth seen from above (the way you see it when you look into the mouth), in a unit box
/// whose top edge faces the lips.
struct ToothShape: Shape {
    let kind: ToothKind

    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + x * rect.width, y: rect.midY + y * rect.height) }
        var path = Path()
        switch kind {
        case .central, .lateral:
            path.move(to: p(-0.5, -0.16))
            path.addCurve(to: p(0.5, -0.16), control1: p(-0.47, -0.52), control2: p(0.47, -0.52))
            path.addCurve(to: p(0, 0.5), control1: p(0.53, 0.12), control2: p(0.3, 0.5))
            path.addCurve(to: p(-0.5, -0.16), control1: p(-0.3, 0.5), control2: p(-0.53, 0.12))
        case .canine:
            path.move(to: p(0, -0.52))
            path.addCurve(to: p(0.5, 0.08), control1: p(0.3, -0.42), control2: p(0.52, -0.12))
            path.addCurve(to: p(0, 0.52), control1: p(0.48, 0.36), control2: p(0.26, 0.52))
            path.addCurve(to: p(-0.5, 0.08), control1: p(-0.26, 0.52), control2: p(-0.48, 0.36))
            path.addCurve(to: p(0, -0.52), control1: p(-0.52, -0.12), control2: p(-0.3, -0.42))
        case .firstMolar, .secondMolar:
            let k: CGFloat = 0.5, r: CGFloat = 0.2
            path.move(to: p(-k + r, -k))
            path.addCurve(to: p(k - r, -k), control1: p(-0.1, -k - 0.05), control2: p(0.1, -k - 0.05))
            path.addCurve(to: p(k, -k + r), control1: p(k - 0.05, -k), control2: p(k, -k + 0.05))
            path.addCurve(to: p(k, k - r), control1: p(k + 0.04, -0.1), control2: p(k + 0.04, 0.1))
            path.addCurve(to: p(k - r, k), control1: p(k, k - 0.05), control2: p(k - 0.05, k))
            path.addCurve(to: p(-k + r, k), control1: p(0.1, k + 0.05), control2: p(-0.1, k + 0.05))
            path.addCurve(to: p(-k, k - r), control1: p(-k + 0.05, k), control2: p(-k, k - 0.05))
            path.addCurve(to: p(-k, -k + r), control1: p(-k - 0.04, 0.1), control2: p(-k - 0.04, -0.1))
            path.addCurve(to: p(-k + r, -k), control1: p(-k, -k + 0.05), control2: p(-k + 0.05, -k))
        }
        path.closeSubpath()
        return path
    }
}

/// The few lines that make a tooth read as a tooth: a biting edge, a cusp, or a molar's grooves.
struct ToothDetailShape: Shape {
    let kind: ToothKind

    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + x * rect.width, y: rect.midY + y * rect.height) }
        var path = Path()
        switch kind {
        case .central, .lateral:
            path.move(to: p(-0.3, -0.2))
            path.addCurve(to: p(0.3, -0.2), control1: p(-0.1, -0.3), control2: p(0.1, -0.3))
        case .canine:
            path.move(to: p(-0.2, 0.06))
            path.addLine(to: p(0, -0.24))
            path.addLine(to: p(0.2, 0.06))
        case .firstMolar, .secondMolar:
            path.move(to: p(0, 0.04)); path.addLine(to: p(-0.2, -0.2))
            path.move(to: p(0, 0.04)); path.addLine(to: p(0.2, -0.2))
            path.move(to: p(0, 0.04)); path.addLine(to: p(0, 0.26))
        }
        return path
    }
}

/// Fine diagonal lines, used as charcoal shading.
struct HatchShape: Shape {
    var spacing: CGFloat = 2.3

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.maxY))
            x += spacing
        }
        return path
    }
}
