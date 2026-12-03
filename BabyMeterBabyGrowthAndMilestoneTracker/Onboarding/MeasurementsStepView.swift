import SwiftUI

struct MeasurementsStepView: View {
    @Bindable var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepScaffold(title: "Birth measurements", subtitle: "This sets the baseline for growth charts later. Skip anything you don't have handy.") {
            VStack(alignment: .leading, spacing: 18) {
                measurementField(label: "Birth weight (kg)", placeholder: "e.g. 3.3", text: $viewModel.birthWeightKg)
                measurementField(label: "Birth length (cm)", placeholder: "e.g. 50", text: $viewModel.birthLengthCm)
                measurementField(label: "Head circumference (cm)", placeholder: "e.g. 35", text: $viewModel.birthHeadCircCm)
                Spacer()
                OnboardingPrimaryButton("Continue") {
                    viewModel.advance()
                }
            }
        }
    }

    private func measurementField(label: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.bmBodyMedium(14))
                .foregroundStyle(BMColor.textSecondary)
            TextField(placeholder, text: text)
                .keyboardType(.decimalPad)
                .textFieldStyle(BMTextFieldStyle())
        }
    }
}
