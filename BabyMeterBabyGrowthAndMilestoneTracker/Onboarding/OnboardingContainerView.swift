import SwiftUI
import SwiftData

struct OnboardingContainerView: View {
    var onComplete: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = OnboardingViewModel()
    @State private var savedBaby: Baby?

    var body: some View {
        ZStack {
            BMColor.background.ignoresSafeArea()
            FloatingMotifBackground()

            VStack(spacing: 0) {
                if viewModel.step != .paywall {
                    header
                }
                stepContent
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .trailing)),
                        removal: .opacity.combined(with: .move(edge: .leading))
                    ))
                    .animation(.easeInOut(duration: 0.35), value: viewModel.step)
            }
        }
        .onChange(of: viewModel.step) { _, step in
            guard step == .paywall, savedBaby == nil else { return }
            savedBaby = viewModel.createBaby(in: modelContext)
            try? modelContext.save()
        }
    }

    private var header: some View {
        HStack {
            if viewModel.step != .welcome {
                Button { viewModel.goBack() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(BMColor.textPrimary)
                        .padding(10)
                        .background(BMColor.cardBackground)
                        .clipShape(Circle())
                }
            }
            Spacer()
            if viewModel.step != .welcome {
                OnboardingProgressDots(total: OnboardingStep.allCases.count - 1, currentIndex: viewModel.step.rawValue - 1)
            }
            Spacer()
            if viewModel.step != .welcome { Color.clear.frame(width: 36, height: 36) }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch viewModel.step {
        case .welcome:
            WelcomeStepView(viewModel: viewModel)
        case .babyBasics:
            BabyBasicsStepView(viewModel: viewModel)
        case .birthHistory:
            BirthHistoryStepView(viewModel: viewModel)
        case .measurements:
            MeasurementsStepView(viewModel: viewModel)
        case .feedingHistory:
            FeedingHistoryStepView(viewModel: viewModel)
        case .paywall:
            PaywallStepView(onFinish: finishOnboarding)
        }
    }

    private func finishOnboarding(startTrial: Bool) {
        guard let baby = savedBaby else { return }
        UserDefaults.standard.set(true, forKey: AppStorageKey.hasCompletedOnboarding)
        let remindersEnabled = UserDefaults.standard.object(forKey: AppStorageKey.milestoneRemindersEnabled) as? Bool ?? true
        Task { await MilestoneNotificationManager.shared.refreshReminders(for: baby, enabled: remindersEnabled) }
        onComplete()
    }
}
