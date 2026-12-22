import SwiftUI
import UIKit

/// The motion language of BabyMeter: calm, springy, never jumpy.
/// Every animation in the app uses one of these curves.
enum Motion {
    /// Default for state changes: moves at once and settles quickly, like the system's own.
    static let fluid = Animation.spring(response: 0.34, dampingFraction: 0.86)
    /// Taps, toggles, selections.
    static let snappy = Animation.spring(response: 0.26, dampingFraction: 0.8)
    /// Celebratory pops.
    static let bouncy = Animation.spring(response: 0.48, dampingFraction: 0.6)
    /// Large surfaces and screen changes.
    static let gentle = Animation.spring(response: 0.5, dampingFraction: 0.92)
}

/// Generators are kept and warmed up: making one per tap wakes the Taptic Engine cold, which is late
/// to the finger and costs the frame the tap lands on.
@MainActor
enum Haptics {
    private static var impacts: [Int: UIImpactFeedbackGenerator] = [:]
    private static let selection = UISelectionFeedbackGenerator()
    private static let notice = UINotificationFeedbackGenerator()

    static func warmUp() {
        impact(.light).prepare()
        selection.prepare()
    }

    private static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) -> UIImpactFeedbackGenerator {
        if let g = impacts[style.rawValue] { return g }
        let g = UIImpactFeedbackGenerator(style: style)
        impacts[style.rawValue] = g
        return g
    }

    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let g = impact(style)
        g.impactOccurred()
        g.prepare()
    }

    static func select() {
        selection.selectionChanged()
        selection.prepare()
    }

    static func success() { notice.notificationOccurred(.success) }

    static func warning() { notice.notificationOccurred(.warning) }

    /// A little rhythm for big moments: success, then two soft taps.
    static func celebrate() {
        success()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            tap(.soft)
            try? await Task.sleep(for: .milliseconds(160))
            tap(.rigid)
        }
    }
}

// MARK: - Reveal on appear

/// Content rises and fades in the first time it appears. Quick and barely staggered: the page should
/// feel already there, not like it is being put together in front of you.
struct RevealModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .onAppear {
                guard !shown else { return }
                withAnimation(Motion.fluid.delay(min(Double(index), 5) * 0.022)) { shown = true }
            }
    }
}

extension View {
    func reveal(_ index: Int = 0) -> some View { modifier(RevealModifier(index: index)) }

    /// A soft shadow cast by a plain rounded shape behind the content. A shadow put on the content itself
    /// is worked out again from its pixels on every frame it moves; this one is drawn once.
    func softShadow(cornerRadius: CGFloat, color: Color = .black, opacity: Double, radius: CGFloat, y: CGFloat) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Palette.surface.shadow(.drop(color: color.opacity(opacity), radius: radius, y: y)))
        }
    }
}

// MARK: - Press feedback

/// Squishes on touch and springs back — for any tappable card.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.965

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? -0.02 : 0)
            .animation(Motion.snappy, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
}

// MARK: - Stretchy header

/// Stretches a header image when the scroll view is pulled down.
struct StretchyHeader: ViewModifier {
    func body(content: Content) -> some View {
        content.visualEffect { effect, proxy in
            let pull = max(0, proxy.frame(in: .scrollView).minY)
            // Grows from its foot, so the photo always reaches the bottom edge of its card.
            return effect.scaleEffect(1 + pull / 600, anchor: .bottom)
        }
    }
}

extension View {
    func stretchyHeader() -> some View { modifier(StretchyHeader()) }
}

// MARK: - Breathing glow

/// A slow, calm pulse — used to invite a tap without shouting.
struct BreathingGlow: ViewModifier {
    var color: Color = Palette.clay
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .background {
                // Only the opacity of a still glow moves; its blur is never recomputed.
                Circle().fill(RadialGradient(colors: [color.opacity(0.4), color.opacity(0)], center: .center, startRadius: 10, endRadius: 40))
                    .scaleEffect(1.55)
                    .opacity(on ? 1 : 0.25)
            }
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { on = true }
            }
    }
}

extension View {
    func breathingGlow(_ color: Color = Palette.clay) -> some View { modifier(BreathingGlow(color: color)) }
}

// MARK: - Animated number

/// Rolls digits when the value changes.
struct RollingNumber: View {
    let value: Int
    var font: Font = .serif(.title2)
    var color: Color = Palette.ink

    var body: some View {
        Text("\(value)")
            .font(font)
            .foregroundStyle(color)
            .contentTransition(.numericText(value: Double(value)))
            .animation(Motion.snappy, value: value)
    }
}

// MARK: - Sliding segmented control

/// A segmented control whose selection pill glides between options.
struct FluidSegmented<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let selected = option.value == selection
                Button {
                    Haptics.select()
                    withAnimation(Motion.fluid) { selection = option.value }
                } label: {
                    Text(option.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 6)
                        .foregroundStyle(selected ? Palette.ink : Palette.inkSoft)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(Palette.surface)
                                    .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Palette.sunken, in: Capsule())
    }
}
