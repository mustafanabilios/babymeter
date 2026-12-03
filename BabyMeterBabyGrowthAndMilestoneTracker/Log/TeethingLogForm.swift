import SwiftUI
import SwiftData

struct TeethingLogForm: View {
    @Bindable var baby: Baby
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var toothName = TeethingData.primaryTeeth.first?.name ?? ""
    @State private var date = Date.now

    private var loggedNames: Set<String> { Set(baby.teethingRecords.map(\.toothName)) }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Tooth", selection: $toothName) {
                    ForEach(TeethingData.primaryTeeth) { tooth in
                        Text("\(tooth.name) \(loggedNames.contains(tooth.name) ? "✓" : "")").tag(tooth.name)
                    }
                }
                DatePicker("Erupted on", selection: $date, in: baby.dateOfBirth...Date.now, displayedComponents: .date)
            }
            .navigationTitle("Log a Tooth")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
        }
    }

    private func save() {
        let record = TeethingRecord(toothName: toothName, eruptedDate: date)
        baby.teethingRecords.append(record)
        try? modelContext.save()
        dismiss()
    }
}
