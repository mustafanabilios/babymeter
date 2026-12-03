import SwiftUI

struct WelcomeStepView: View {
    @Bindable var viewModel: OnboardingViewModel
    @State private var appear = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 40)
            heroBadge
            Spacer(minLength: 28)
            VStack(spacing: 10) {
                Text("You're starting the most meaningful job in the world.")
                    .font(.bmHeading(26))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(BMColor.textPrimary)
                Text("Congratulations on your baby. We're here to help you understand every step of the way — gently, and without the guesswork.")
                    .font(.bmBody(15))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(BMColor.textSecondary)
            }
            .padding(.horizontal, 32)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 14)
            Spacer()
            actions
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.6).delay(0.1)) { appear = true }
        }
    }

    private var heroBadge: some View {
        Image("baby_app_icon_1024")
            .resizable()
            .scaledToFit()
            .frame(width: 164, height: 164)
            .clipShape(RoundedRectangle(cornerRadius: 38, style: .continuous))
            .shadow(color: BMColor.coral.opacity(0.22), radius: 20, y: 10)
            .accessibilityLabel("BabyMeter")
            .scaleEffect(appear ? 1 : 0.7)
            .opacity(appear ? 1 : 0)
    }

    private var actions: some View {
        VStack(spacing: 12) {
            Button {
                viewModel.advance()
            } label: {
                Text("Get Started")
                    .font(.bmBodyMedium(16))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(BMColor.heroGradient)
                    .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
            }
            Text("All your data stays private on this device.")
                .font(.bmBody(12))
                .foregroundStyle(BMColor.textSecondary)
                .multilineTextAlignment(.center)
        }
    }
}
