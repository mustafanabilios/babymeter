import SwiftUI

struct BabyBasicsStepView: View {
    @Bindable var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepScaffold(title: "Tell us about your baby", subtitle: "This helps us personalize milestones just for them.") {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Baby's name")
                        .font(.bmBodyMedium(14))
                        .foregroundStyle(BMColor.textSecondary)
                    TextField("e.g. Mia", text: $viewModel.name)
                        .textFieldStyle(BMTextFieldStyle())
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Sex")
                        .font(.bmBodyMedium(14))
                        .foregroundStyle(BMColor.textSecondary)
                    Picker("Sex", selection: $viewModel.sex) {
                        Text("Girl").tag("female")
                        Text("Boy").tag("male")
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Date of birth")
                        .font(.bmBodyMedium(14))
                        .foregroundStyle(BMColor.textSecondary)
                    DatePicker("", selection: $viewModel.dateOfBirth, in: ...Date.now, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .labelsHidden()
                }

                Spacer()
                OnboardingPrimaryButton("Continue", isEnabled: viewModel.canAdvanceFromBabyBasics) {
                    viewModel.advance()
                }
            }
        }
    }
}

struct BMTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .font(.bmBody(17))
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(BMColor.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: BMRadius.control, style: .continuous))
    }
}
