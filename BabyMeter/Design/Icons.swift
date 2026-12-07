import SwiftUI

// MARK: - Path parsing

/// Parses the absolute M / L / C / Z path data produced by scripts/icons.py.
enum IconPathCache {
    private static var cache: [BMIcon: Path] = [:]

    static func path(for icon: BMIcon) -> Path {
        if let hit = cache[icon] { return hit }
        let parsed = parse(icon.pathData)
        cache[icon] = parsed
        return parsed
    }

    static func parse(_ data: String) -> Path {
        var path = Path()
        var numbers: [CGFloat] = []
        var command: Character = " "

        func flush() {
            switch command {
            case "M" where numbers.count >= 2:
                path.move(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "L" where numbers.count >= 2:
                path.addLine(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "C" where numbers.count >= 6:
                path.addCurve(to: CGPoint(x: numbers[4], y: numbers[5]),
                              control1: CGPoint(x: numbers[0], y: numbers[1]),
                              control2: CGPoint(x: numbers[2], y: numbers[3]))
            case "Z":
                path.closeSubpath()
            default:
                break
            }
            numbers.removeAll(keepingCapacity: true)
        }

        var token = ""
        func endToken() {
            if !token.isEmpty, let value = Double(token) { numbers.append(CGFloat(value)) }
            token = ""
        }

        for ch in data {
            if ch == "M" || ch == "L" || ch == "C" || ch == "Z" {
                endToken()
                flush()
                command = ch
                if ch == "Z" { flush(); command = " " }
            } else if ch == " " || ch == "," {
                endToken()
            } else if ch == "-" && !token.isEmpty {
                endToken()
                token.append(ch)
            } else {
                token.append(ch)
            }
        }
        endToken()
        flush()
        return path
    }
}

struct IconShape: Shape {
    let icon: BMIcon

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        let dx = rect.minX + (rect.width - 24 * scale) / 2
        let dy = rect.minY + (rect.height - 24 * scale) / 2
        let transform = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
        return IconPathCache.path(for: icon).applying(transform)
    }
}

// MARK: - Icon view

/// A BabyMeter icon. Changing `drawTrigger` makes the icon draw itself in again.
struct BMIconView: View {
    let icon: BMIcon
    var size: CGFloat = 24
    var color: Color = Palette.clay
    var weight: CGFloat = 1.6
    var drawTrigger: Int = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 1

    var body: some View {
        IconShape(icon: icon)
            .trim(from: 0, to: progress)
            .stroke(color, style: StrokeStyle(lineWidth: weight * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .onChange(of: drawTrigger) { _, _ in
                guard !reduceMotion else { return }
                progress = 0
                withAnimation(.easeOut(duration: 0.65)) { progress = 1 }
            }
            .accessibilityHidden(true)
    }
}

/// An organic, slightly irregular blob — softer than a rounded square.
struct BlobShape: Shape {
    var seed: Int = 0

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let wobble: [CGFloat] = [[0.02, -0.03, 0.025, -0.02], [-0.025, 0.02, -0.02, 0.03], [0.03, 0.02, -0.03, -0.02]][abs(seed) % 3]
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + w * 0.5, y: rect.minY + h * wobble[0]))
        p.addCurve(to: CGPoint(x: rect.maxX - w * wobble[1], y: rect.minY + h * 0.5),
                   control1: CGPoint(x: rect.minX + w * 0.86, y: rect.minY + h * (0.0 + wobble[0])),
                   control2: CGPoint(x: rect.maxX - w * wobble[1], y: rect.minY + h * 0.16))
        p.addCurve(to: CGPoint(x: rect.minX + w * 0.5, y: rect.maxY - h * wobble[2]),
                   control1: CGPoint(x: rect.maxX - w * wobble[1], y: rect.minY + h * 0.86),
                   control2: CGPoint(x: rect.minX + w * 0.84, y: rect.maxY - h * wobble[2]))
        p.addCurve(to: CGPoint(x: rect.minX + w * wobble[3], y: rect.minY + h * 0.5),
                   control1: CGPoint(x: rect.minX + w * 0.15, y: rect.maxY - h * wobble[2]),
                   control2: CGPoint(x: rect.minX + w * wobble[3], y: rect.minY + h * 0.85))
        p.addCurve(to: CGPoint(x: rect.minX + w * 0.5, y: rect.minY + h * wobble[0]),
                   control1: CGPoint(x: rect.minX + w * wobble[3], y: rect.minY + h * 0.14),
                   control2: CGPoint(x: rect.minX + w * 0.15, y: rect.minY + h * wobble[0]))
        p.closeSubpath()
        return p
    }
}

/// Icon on a soft tinted blob, used for every content icon in the app.
struct IconBlob: View {
    let icon: BMIcon
    var tint: Color = Palette.clay
    var size: CGFloat = 44
    var drawTrigger: Int = 0

    var body: some View {
        ZStack {
            BlobShape(seed: icon.rawValue.count)
                .fill(tint.opacity(0.14))
            BMIconView(icon: icon, size: size * 0.56, color: tint, weight: 1.7, drawTrigger: drawTrigger)
        }
        .frame(width: size, height: size)
    }
}

extension FirstKind {
    var icon: BMIcon { BMIcon(rawValue: id) ?? .sparkle }
}

extension FirstMoment {
    var icon: BMIcon { catalogItem?.icon ?? .sparkle }
}

extension GuideTopic {
    var icon: BMIcon { BMIcon(rawValue: rawValue) ?? .guide }
}

extension MilestoneArea {
    var icon: BMIcon { BMIcon(rawValue: rawValue) ?? .sparkle }
}

extension Concern {
    var icon: BMIcon { BMIcon(rawValue: rawValue) ?? .sparkle }
}
