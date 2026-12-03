import SwiftUI
import SwiftData

/// A focused form for adding an additional baby's own profile.
/// Skips the celebratory welcome/paywall screens used for the very first baby —
/// those are app-wide, not per-baby — but captures the same profile fields.
struct AddBabyView: View {
    /// Called after the new baby has been inserted and saved, so the caller can select it.
    var onCreated: (Baby) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var sex = "female"
    @State private var dateOfBirth = Date.now
    @State private var wasHospitalized = false
    @State private var hospitalizationNotes = ""
    @State private var hasDiagnosedCondition = false
    @State private var diagnosedConditionNotes = ""
    @State private var gestationalAgeWeeks = ""
    @State private var birthWeightKg = ""
    @State private var birthLengthCm = ""
    @State private var birthHeadCircCm = ""
    @State private var feedingMethod = "breastfed"
    @State private var familyHistoryNotes = ""
    @State private var themeID = BabyTheme.default.id

    private var canSave: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                basicsSection
                themeSection
                historySection
                measurementsSection
                feedingSection
            }
            .navigationTitle("Add a Baby")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { save() }.disabled(!canSave)
                }
            }
        }
    }

    private var basicsSection: some View {
        Section("Baby basics") {
            TextField("Name", text: $name)
            Picker("Sex", selection: $sex) {
                Text("Girl").tag("female")
                Text("Boy").tag("male")
            }
            DatePicker("Date of birth", selection: $dateOfBirth, in: ...Date.now, displayedComponents: .date)
        }
    }

    private var themeSection: some View {
        Section("Baby's color theme") {
            ThemePickerGrid(selectedThemeID: $themeID)
        }
    }

    private var historySection: some View {
        Section("Birth & health history") {
            TextField("Gestational age (weeks)", text: $gestationalAgeWeeks)
                .keyboardType(.numberPad)
            Toggle("Hospitalized before", isOn: $wasHospitalized)
            if wasHospitalized {
                TextField("Details (optional)", text: $hospitalizationNotes)
            }
            Toggle("Has diagnosed condition", isOn: $hasDiagnosedCondition)
            if hasDiagnosedCondition {
                TextField("Details (optional)", text: $diagnosedConditionNotes)
            }
        }
    }

    private var measurementsSection: some View {
        Section("Birth measurements (optional)") {
            TextField("Birth weight (kg)", text: $birthWeightKg).keyboardType(.decimalPad)
            TextField("Birth length (cm)", text: $birthLengthCm).keyboardType(.decimalPad)
            TextField("Head circumference (cm)", text: $birthHeadCircCm).keyboardType(.decimalPad)
        }
    }

    private var feedingSection: some View {
        Section("Feeding & family history") {
            Picker("Feeding method", selection: $feedingMethod) {
                Text("Breastfed").tag("breastfed")
                Text("Formula").tag("formula")
                Text("Mixed").tag("mixed")
            }
            TextField("Family history (optional)", text: $familyHistoryNotes)
        }
    }

    private func save() {
        let baby = Baby(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            sex: sex,
            dateOfBirth: dateOfBirth
        )
        baby.wasHospitalized = wasHospitalized
        baby.hospitalizationNotes = hospitalizationNotes.isEmpty ? nil : hospitalizationNotes
        baby.hasDiagnosedCondition = hasDiagnosedCondition
        baby.diagnosedConditionNotes = diagnosedConditionNotes.isEmpty ? nil : diagnosedConditionNotes
        baby.gestationalAgeWeeks = Int(gestationalAgeWeeks)
        baby.birthWeightKg = Double(birthWeightKg)
        baby.birthLengthCm = Double(birthLengthCm)
        baby.birthHeadCircCm = Double(birthHeadCircCm)
        baby.feedingMethod = feedingMethod
        baby.familyHistoryNotes = familyHistoryNotes.isEmpty ? nil : familyHistoryNotes
        baby.themeID = themeID

        modelContext.insert(baby)
        try? modelContext.save()
        onCreated(baby)
        dismiss()
    }
}
