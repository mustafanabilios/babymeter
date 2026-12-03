import SwiftUI

struct OnboardingProgressDots: View {
    let total: Int
    let currentIndex: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index <= currentIndex ? BMColor.coral : BMColor.coral.opacity(0.2))
                    .frame(width: index == currentIndex ? 22 : 8, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: currentIndex)
            }
        }
    }
}

/// Soft looping floating shapes to make onboarding feel alive.
struct FloatingMotifBackground: View {
    @State private var animate = false
    private let symbols = ["star.fill", "cloud.fill", "sparkles", "heart.fill"]

    var body: some View {
        ZStack {
            ForEach(0..<symbols.count, id: \.self) { i in
                Image(systemName: symbols[i])
                    .font(.system(size: CGFloat(24 + i * 6)))
                    .foregroundStyle(BMColor.lavender.opacity(0.18))
                    .offset(
                        x: CGFloat([-120, 110, -90, 130][i % 4]),
                        y: (animate ? -14 : 14) + CGFloat([-260, -160, 220, 300][i % 4])
                    )
                    .animation(
                        .easeInOut(duration: Double(3 + i)).repeatForever(autoreverses: true),
                        value: animate
                    )
            }
        }
        .onAppear { animate = true }
        .allowsHitTesting(false)
    }
}

struct OnboardingPrimaryButton: View {
    let title: String
    let isEnabled: Bool
    let action: () -> Void

    init(_ title: String, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.bmBodyMedium(17))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .foregroundStyle(.white)
                .background(isEnabled ? BMColor.heroGradient : LinearGradient(colors: [.gray.opacity(0.4)], startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
        }
        .disabled(!isEnabled)
    }
}

struct OnboardingStepScaffold<Content: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.bmHeading(28))
                    .foregroundStyle(BMColor.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.bmBody(15))
                        .foregroundStyle(BMColor.textSecondary)
                }
            }
            content
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
    }
}
