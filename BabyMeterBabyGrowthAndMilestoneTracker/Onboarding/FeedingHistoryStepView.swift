import SwiftUI

struct FeedingHistoryStepView: View {
    @Bindable var viewModel: OnboardingViewModel

    var body: some View {
        OnboardingStepScaffold(title: "Feeding & family history", subtitle: "Every family is different — there's no right answer here.") {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Feeding method")
                        .font(.bmBodyMedium(14))
                        .foregroundStyle(BMColor.textSecondary)
                    Picker("Feeding", selection: $viewModel.feedingMethod) {
                        Text("Breastfed").tag("breastfed")
                        Text("Formula").tag("formula")
                        Text("Mixed").tag("mixed")
                    }
                    .pickerStyle(.segmented)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Family history worth noting")
                        .font(.bmBodyMedium(14))
                        .foregroundStyle(BMColor.textSecondary)
                    Text("e.g. hearing loss, speech delay — optional, never a risk score.")
                        .font(.bmBody(12))
                        .foregroundStyle(BMColor.textSecondary)
                    TextField("Optional notes", text: $viewModel.familyHistoryNotes, axis: .vertical)
                        .lineLimit(3, reservesSpace: true)
                        .textFieldStyle(BMTextFieldStyle())
                }
                Spacer()
                OnboardingPrimaryButton("Continue") {
                    viewModel.advance()
                }
            }
        }
    }
}
