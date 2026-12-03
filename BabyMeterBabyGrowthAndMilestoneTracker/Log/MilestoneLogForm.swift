import SwiftUI
import SwiftData

struct MilestoneLogForm: View {
    @Bindable var baby: Baby
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Mode = .fromLibrary
    @State private var selectedMilestoneId: String?
    @State private var customTitle = ""
    @State private var date = Date.now

    private enum Mode: String, CaseIterable { case fromLibrary, custom; var title: String { UserFacingLabel.resolve("milestone.log.\(rawValue)", context: "milestone log mode") } }

    private var achievedIds: Set<String> { Set(baby.milestoneEvents.map(\.milestoneId)) }
    private var availableMilestones: [Milestone] {
        MilestoneSeedData.all.filter { !achievedIds.contains($0.id) }.sorted { $0.ageMonths < $1.ageMonths }
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                Section {
                    if mode == .fromLibrary {
                        Picker("Milestone", selection: $selectedMilestoneId) {
                            Text("Select…").tag(String?.none)
                            ForEach(availableMilestones) { milestone in
                                Text("\(milestone.description) (\(milestone.ageLabel))").tag(Optional(milestone.id))
                            }
                        }
                    } else {
                        TextField("e.g. First crawl, first tooth, first word", text: $customTitle)
                    }
                }

                Section("When") {
                    DatePicker("Date", selection: $date, in: baby.dateOfBirth...Date.now, displayedComponents: .date)
                }
            }
            .navigationTitle("Log a Milestone")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(!canSave) }
            }
        }
    }

    private var canSave: Bool {
        mode == .fromLibrary ? selectedMilestoneId != nil : !customTitle.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func save() {
        let id = mode == .fromLibrary ? (selectedMilestoneId ?? "") : "custom_\(UUID().uuidString.prefix(6))"
        let note = mode == .custom ? customTitle : nil
        let event = MilestoneEvent(milestoneId: id, achievedDate: date, note: note)
        baby.milestoneEvents.append(event)
        try? modelContext.save()
        dismiss()
    }
}
