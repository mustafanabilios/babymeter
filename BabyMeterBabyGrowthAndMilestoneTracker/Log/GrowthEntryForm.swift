import SwiftUI
import SwiftData

struct GrowthEntryForm: View {
    @Bindable var baby: Baby
    let unitSystem: UnitSystem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var date = Date.now
    @State private var heightText = ""
    @State private var weightText = ""
    @State private var headCircText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("When") {
                    DatePicker("Date", selection: $date, in: baby.dateOfBirth...Date.now, displayedComponents: .date)
                }
                Section("Measurements") {
                    TextField("Height / length (\(UnitConverter.lengthUnitLabel(unitSystem)))", text: $heightText)
                        .keyboardType(.decimalPad)
                    TextField("Weight (\(UnitConverter.weightUnitLabel(unitSystem)))", text: $weightText)
                        .keyboardType(.decimalPad)
                    TextField("Head circumference (\(UnitConverter.lengthUnitLabel(unitSystem)))", text: $headCircText)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("Log Growth")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(!hasAnyValue) }
            }
        }
    }

    private var hasAnyValue: Bool {
        !heightText.isEmpty || !weightText.isEmpty || !headCircText.isEmpty
    }

    private func save() {
        let heightCm = parsed(heightText, isLength: true)
        let weightKg = parsed(weightText, isLength: false)
        let headCm = parsed(headCircText, isLength: true)
        let log = GrowthLog(date: date, heightCm: heightCm, weightKg: weightKg, headCircCm: headCm)
        baby.growthLogs.append(log)
        try? modelContext.save()
        dismiss()
    }

    private func parsed(_ text: String, isLength: Bool) -> Double? {
        guard let value = Double(text) else { return nil }
        guard unitSystem == .imperial else { return value }
        return isLength ? UnitConverter.inchesToCm(value) : UnitConverter.lbToKg(value)
    }
}
