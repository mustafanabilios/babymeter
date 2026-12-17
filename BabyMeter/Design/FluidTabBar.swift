import SwiftUI

// A floating, liquid tab bar: the selection is a warm clay droplet whose head leaps to
// the new tab while its tail stretches, necks and snaps after it. The chosen icon turns
// white, draws itself in and bounces. Gooey metaball technique adapted from Motionary's
// "Gooey Tab Blob" (MIT, github.com/alanfeiyuchang/motionary-ios-animations).

extension MainTab: CaseIterable, Identifiable {
    static var allCases: [MainTab] { [.today, .grow, .guide, .memories] }
    var id: Self { self }

    var index: Int { MainTab.allCases.firstIndex(of: self) ?? 0 }

    var title: String {
        switch self {
        case .today: tr("Today", "اليوم")
        case .grow: tr("Growth", "النمو")
        case .guide: tr("Guide", "الدليل")
        case .memories: tr("Memories", "الذكريات")
        }
    }

    var icon: BMIcon {
        switch self {
        case .today: .today
        case .grow: .growth
        case .guide: .guide
        case .memories: .memories
        }
    }
}

struct FluidTabBar: View {
    @Binding var selection: MainTab
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var head: CGFloat = 0
    @State private var tail: CGFloat = 0
    @State private var draws: [MainTab: Int] = [:]
    @State private var pops: [MainTab: Int] = [:]
    @State private var appeared = false

    private let tabs = MainTab.allCases

    var body: some View {
        ZStack {
            barBackground
            GooeyHeadLayer(head: head, tail: tail, count: tabs.count, rightToLeft: direction == .rightToLeft)
                .padding(.horizontal, 6)
            HStack(spacing: 0) {
                ForEach(tabs) { tab in item(tab) }
            }
            .padding(.horizontal, 6)
        }
        .frame(height: 66)
        .frame(maxWidth: 440)
        .onAppear {
            let i = CGFloat(selection.index)
            head = i
            tail = i
            guard !appeared else { return }
            appeared = true
            draws[selection, default: 0] += 1
        }
        .onChange(of: selection) { _, newValue in move(to: newValue) }
    }

    @ViewBuilder
    private var barBackground: some View {
        if #available(iOS 26.0, *) {
            Capsule()
                .fill(.clear)
                .glassEffect(.regular, in: Capsule())
                .shadow(color: .black.opacity(0.10), radius: 18, y: 8)
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        }
    }

    private func item(_ tab: MainTab) -> some View {
        let selected = tab == selection
        return Button {
            if selected {
                pops[tab, default: 0] += 1
                Haptics.tap(.soft)
            } else {
                Haptics.select()
                withAnimation(Motion.fluid) { selection = tab }
            }
        } label: {
            VStack(spacing: 3) {
                BMIconView(icon: tab.icon, size: 25,
                           color: selected ? Palette.onAccent : Palette.inkSoft,
                           weight: selected ? 1.9 : 1.6,
                           drawTrigger: draws[tab, default: 0])
                    .keyframeAnimator(initialValue: 1.0, trigger: pops[tab, default: 0]) { content, scale in
                        content.scaleEffect(scale)
                    } keyframes: { _ in
                        KeyframeTrack {
                            CubicKeyframe(0.78, duration: 0.09)
                            SpringKeyframe(1.14, duration: 0.18, spring: .bouncy)
                            SpringKeyframe(1.0, duration: 0.32, spring: .smooth)
                        }
                    }
                if !selected {
                    Text(tab.title)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .transition(.opacity.combined(with: .scale(scale: 0.7)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func move(to tab: MainTab) {
        let target = CGFloat(tab.index)
        draws[tab, default: 0] += 1
        pops[tab, default: 0] += 1
        if reduceMotion {
            head = target
            tail = target
            return
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { head = target }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.08)) { tail = target }
    }
}

/// Animates only the head and hands the tail through, so both springs stay independent.
private struct GooeyHeadLayer: View, Animatable {
    var head: CGFloat
    let tail: CGFloat
    let count: Int
    let rightToLeft: Bool

    var animatableData: CGFloat {
        get { head }
        set { head = newValue }
    }

    var body: some View {
        GooeyTailLayer(head: head, tail: tail, count: count, rightToLeft: rightToLeft)
    }
}

/// Draws the head and tail as one thresholded metaball, filled with a warm clay gradient.
private struct GooeyTailLayer: View, Animatable {
    let head: CGFloat
    var tail: CGFloat
    let count: Int
    let rightToLeft: Bool

    var animatableData: CGFloat {
        get { tail }
        set { tail = newValue }
    }

    var body: some View {
        LinearGradient(colors: [Color(light: 0xD8774F, dark: 0xFFD9AA), Palette.clay, Color(light: 0xA2462B, dark: 0xF2AE6C)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .mask {
                Canvas { context, size in
                    context.addFilter(.alphaThreshold(min: 0.5, color: .white))
                    context.addFilter(.blur(radius: 8))
                    context.drawLayer { layer in
                        let slot = size.width / CGFloat(max(count, 1))
                        let midY = size.height / 2
                        func x(_ position: CGFloat) -> CGFloat {
                            let p = rightToLeft ? CGFloat(count - 1) - position : position
                            return (p + 0.5) * slot
                        }
                        let headX = x(head), tailX = x(tail)
                        let distance = abs(headX - tailX)
                        let headRadius: CGFloat = 25
                        let tailRadius = max(25 - distance * 0.08, 13)
                        layer.fill(Path(ellipseIn: CGRect(x: headX - headRadius, y: midY - headRadius, width: headRadius * 2, height: headRadius * 2)), with: .color(.white))
                        layer.fill(Path(ellipseIn: CGRect(x: tailX - tailRadius, y: midY - tailRadius, width: tailRadius * 2, height: tailRadius * 2)), with: .color(.white))
                        let neck = max(22 - distance * 0.12, 0)
                        if neck > 0 {
                            let bridge = CGRect(x: min(headX, tailX), y: midY - neck / 2, width: distance, height: neck)
                            layer.fill(Path(roundedRect: bridge, cornerRadius: neck / 2), with: .color(.white))
                        }
                    }
                }
                .blur(radius: 0.5)
                .drawingGroup()   // the metaball is rendered on the GPU, off the main thread's drawing
            }
            .shadow(color: Palette.clay.opacity(0.35), radius: 10, y: 4)
            .allowsHitTesting(false)
    }
}
