import SwiftUI
import UIKit

/// The motion language of BabyMeter: calm, springy, never jumpy.
/// Every animation in the app uses one of these curves.
enum Motion {
    /// Default for state changes: settles quickly with a soft overshoot.
    static let fluid = Animation.spring(response: 0.42, dampingFraction: 0.82)
    /// Taps, toggles, selections.
    static let snappy = Animation.spring(response: 0.3, dampingFraction: 0.76)
    /// Celebratory pops.
    static let bouncy = Animation.spring(response: 0.48, dampingFraction: 0.6)
    /// Large surfaces and screen changes.
    static let gentle = Animation.spring(response: 0.65, dampingFraction: 0.9)
}

enum Haptics {
    static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func select() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    /// A little rhythm for big moments: success, then two soft taps.
    static func celebrate() {
        success()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { tap(.soft) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { tap(.rigid) }
    }
}

// MARK: - Reveal on appear

/// Content rises, sharpens and fades in the first time it appears, staggered by index.
struct RevealModifier: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 22)
            .blur(radius: shown || reduceMotion ? 0 : 8)
            .scaleEffect(shown || reduceMotion ? 1 : 0.97, anchor: .top)
            .onAppear {
                guard !shown else { return }
                withAnimation(Motion.fluid.delay(min(Double(index), 8) * 0.065)) { shown = true }
            }
    }
}

extension View {
    func reveal(_ index: Int = 0) -> some View { modifier(RevealModifier(index: index)) }

    /// Cards ease back slightly as they leave the viewport while scrolling.
    func scrollDepth() -> some View {
        scrollTransition(.interactive, axis: .vertical) { content, phase in
            content
                .scaleEffect(phase.isIdentity ? 1 : 0.95)
                .opacity(phase.isIdentity ? 1 : 0.55)
                .blur(radius: phase.isIdentity ? 0 : 1.2)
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
            return effect
                .scaleEffect(1 + pull / 600, anchor: .bottom)
                .offset(y: -pull * 0.35)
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
            .shadow(color: color.opacity(on ? 0.35 : 0.08), radius: on ? 16 : 6)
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
