import SwiftUI

struct BirthHistoryStepView: View {
    @Bindable var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepScaffold(title: "Birth & health history", subtitle: "Totally optional — this just helps us tailor gentle guidance.") {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    toggleSection(
                        title: "Has your baby been hospitalized before?",
                        isOn: $viewModel.wasHospitalized,
                        notes: $viewModel.hospitalizationNotes,
                        placeholder: "Optional details"
                    )
                    toggleSection(
                        title: "Any diagnosed condition?",
                        isOn: $viewModel.hasDiagnosedCondition,
                        notes: $viewModel.diagnosedConditionNotes,
                        placeholder: "Optional details"
                    )
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Gestational age at birth (weeks)")
                            .font(.bmBodyMedium(14))
                            .foregroundStyle(BMColor.textSecondary)
                        TextField("e.g. 39", text: $viewModel.gestationalAgeWeeks)
                            .keyboardType(.numberPad)
                            .textFieldStyle(BMTextFieldStyle())
                        Text("Full term is typically 36–40 weeks.")
                            .font(.bmBody(12))
                            .foregroundStyle(BMColor.textSecondary)
                    }
                    OnboardingPrimaryButton("Continue") {
                        viewModel.advance()
                    }
                }
            }
        }
    }

    private func toggleSection(title: String, isOn: Binding<Bool>, notes: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(title, isOn: isOn)
                .font(.bmBodyMedium(15))
                .tint(BMColor.coral)
            if isOn.wrappedValue {
                TextField(placeholder, text: notes)
                    .textFieldStyle(BMTextFieldStyle())
            }
        }
        .padding(16)
        .background(BMColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: BMRadius.card, style: .continuous))
    }
}
