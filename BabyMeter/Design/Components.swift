import SwiftUI
import PhotosUI

// MARK: - Layout

enum Metrics {
    static let radius: CGFloat = 22
    static let smallRadius: CGFloat = 14
    static let pad: CGFloat = 20
    static let readable: CGFloat = 640
}

struct CardModifier: ViewModifier {
    var padding: CGFloat = 18
    var fill: Color = Palette.surface

    func body(content: Content) -> some View {
        // Plain cards are slightly translucent so the paper's watercolour washes glow through.
        let paint = fill == Palette.surface ? Palette.surface.opacity(0.86) : fill
        return content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(paint, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.5))
    }
}

extension View {
    func card(padding: CGFloat = 18, fill: Color = Palette.surface) -> some View {
        modifier(CardModifier(padding: padding, fill: fill))
    }

    /// Keeps reading width comfortable on iPad.
    func readableWidth() -> some View {
        frame(maxWidth: Metrics.readable).frame(maxWidth: .infinity)
    }

    func screenBackground() -> some View {
        background(PaperBackground())
    }
}

// MARK: - Text

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.serif(.title3))
                    .foregroundStyle(Palette.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.clay)
            }
        }
        .padding(.horizontal, 4)
    }
}

struct Eyebrow: View {
    let text: String
    var tint: Color = Palette.inkSoft

    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .tracking(L10n.isArabic ? 0 : 1.2)
            .foregroundStyle(tint)
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Palette.clay

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Palette.onAccent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(tint, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

struct SoftButtonStyle: ButtonStyle {
    var tint: Color = Palette.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Palette.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct ChipStyle: ButtonStyle {
    var selected: Bool = false
    var tint: Color = Palette.clay

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.medium))
            .foregroundStyle(selected ? Palette.onAccent : Palette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(selected ? tint : Palette.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? Color.clear : Palette.hairline, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

// MARK: - Baby avatar

struct BabyPhoto: View {
    let data: Data?
    let name: String
    var key: String = "avatar"
    var size: CGFloat = 64
    var cornerRadius: CGFloat? = nil

    var body: some View {
        Group {
            if let image = ImageTools.thumbnail(for: data, key: key, maxSide: max(size * 3, 300)) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [Palette.claySoft, Palette.butterSoft], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Text(String(name.prefix(1)).uppercased())
                        .font(.serifSize(size * 0.42))
                        .foregroundStyle(Palette.clay)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius ?? size / 2, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Progress ring

struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 6
    var tint: Color = Palette.sage

    var body: some View {
        ZStack {
            Circle().stroke(Palette.sunken, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.smooth(duration: 0.6), value: progress)
        }
    }
}

// MARK: - Badges

struct VerdictBadge: View {
    let verdict: Verdict

    var body: some View {
        Label(verdict.label.text, systemImage: verdict.symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(verdict.tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(verdict.tint.opacity(0.12), in: Capsule())
    }
}

struct PlusBadge: View {
    var body: some View {
        Text("Plus")
            .font(.caption2.weight(.bold))
            .foregroundStyle(Palette.clay)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Palette.claySoft, in: Capsule())
    }
}

struct IconTile: View {
    let symbol: String
    var tint: Color = Palette.clay
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
    }
}

// MARK: - Photo picking

/// Lets the person pick a photo; the result is downscaled before it is stored.
struct PhotoPickerButton<Label: View>: View {
    @Binding var data: Data?
    @ViewBuilder var label: () -> Label
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images, photoLibrary: .shared()) {
            label()
        }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                if let raw = try? await newItem.loadTransferable(type: Data.self),
                   let small = ImageTools.compressed(raw) {
                    await MainActor.run { data = small }
                }
                await MainActor.run { item = nil }
            }
        }
    }
}

/// A soft, slowly breathing gradient used behind onboarding and the paywall.
struct BreathingBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Palette.linen
                WatercolorWash(blobs: [
                    .init(color: Palette.washPeach, x: 0.85, y: 0.06, width: w * 1.0, height: w * 0.8, seed: 5, opacity: 0.6),
                    .init(color: Palette.washHoney, x: 0.95, y: 0.55, width: w * 0.7, height: w * 0.55, seed: 17, opacity: 0.38),
                ])
                .offset(x: phase ? -18 : 14, y: phase ? -12 : 10)
                WatercolorWash(blobs: [
                    .init(color: Palette.washLilac, x: 0.05, y: 0.3, width: w * 0.8, height: w * 0.65, seed: 29, opacity: 0.42),
                    .init(color: Palette.washSky, x: 0.15, y: 0.92, width: w * 0.95, height: w * 0.7, seed: 31, opacity: 0.4),
                ])
                .offset(x: phase ? 16 : -12, y: phase ? 14 : -10)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) { phase = true }
        }
    }
}

// MARK: - Units

enum UnitSystem: String, CaseIterable, Identifiable {
    case metric, imperial
    var id: String { rawValue }

    var title: String {
        switch self {
        case .metric: tr("Metric (kg, cm)", "متري (كغ، سم)")
        case .imperial: tr("Imperial (lb, in)", "إمبراطوري (رطل، إنش)")
        }
    }

    func weight(_ kg: Double) -> String {
        switch self {
        case .metric: return String(format: "%.2f %@", kg, tr("kg", "كغ"))
        case .imperial:
            let totalOz = kg * 35.27396
            let lb = Int(totalOz / 16)
            let oz = Int((totalOz - Double(lb) * 16).rounded())
            return tr("\(lb) lb \(oz) oz", "\(lb) رطل \(oz) أونصة")
        }
    }

    func length(_ cm: Double) -> String {
        switch self {
        case .metric: return String(format: "%.1f %@", cm, tr("cm", "سم"))
        case .imperial: return String(format: "%.1f %@", cm / 2.54, tr("in", "إنش"))
        }
    }

    var weightUnit: String { self == .metric ? tr("kg", "كغ") : tr("lb", "رطل") }
    var lengthUnit: String { self == .metric ? tr("cm", "سم") : tr("in", "إنش") }

    func toKg(_ value: Double) -> Double { self == .metric ? value : value / 2.20462 }
    func toCm(_ value: Double) -> Double { self == .metric ? value : value * 2.54 }
    func fromKg(_ kg: Double) -> Double { self == .metric ? kg : kg * 2.20462 }
    func fromCm(_ cm: Double) -> Double { self == .metric ? cm : cm / 2.54 }
}
