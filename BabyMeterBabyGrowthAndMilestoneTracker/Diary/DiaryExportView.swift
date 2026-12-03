import SwiftUI

enum DiaryExportScope: String, CaseIterable, Identifiable { case all, filtered, dateRange; var id: String { rawValue } }

struct DiaryExportView: View {
    let entries: [DiaryEntry]
    let filteredEntries: [DiaryEntry]
    let filterIsActive: Bool
    let baby: Baby
    @Environment(\.dismiss) private var dismiss
    @State private var scope = DiaryExportScope.all
    @State private var includePhotos = true
    @State private var start = Calendar.current.date(byAdding: .year, value: -1, to: .now)!
    @State private var end = Date.now
    @State private var working = false
    @State private var shareURL: URL?
    @State private var error: String?

    private var selected: [DiaryEntry] {
        let source = scope == .filtered ? filteredEntries : entries
        return source.filter { scope != .dateRange || ($0.date >= start && $0.date <= Calendar.current.date(byAdding: .day, value: 1, to: end)!) }.sorted { $0.date == $1.date ? $0.createdAt < $1.createdAt : $0.date < $1.date }
    }
    var body: some View {
        NavigationStack { Form {
            Section("Export Scope") {
                Picker("Entries", selection: $scope) {
                    Text("All entries").tag(DiaryExportScope.all)
                    if filterIsActive { Text("Current filtered entries").tag(DiaryExportScope.filtered) }
                    Text("Date range").tag(DiaryExportScope.dateRange)
                }
                if scope == .dateRange { DatePicker("From", selection: $start, displayedComponents: .date); DatePicker("Through", selection: $end, in: start..., displayedComponents: .date) }
            }
            Section("Layout") { Toggle("Include photos", isOn: $includePhotos); Text("\(selected.count) entries").foregroundStyle(.secondary) }
            if working { ProgressView("Creating PDF…") }
            if let error { Text(error).foregroundStyle(.red) }
            Button("Create PDF", systemImage: "doc.richtext") { export() }.disabled(working || selected.isEmpty)
        }.navigationTitle("Export Diary").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }.tint(baby.theme.accentColor) }
        .sheet(item: $shareURL) { ActivityShareSheet(items: [$0]) }
    }
    private func export() { working = true; Task { do {
        var photos: [UUID: Data] = [:]; if includePhotos { for entry in selected { photos[entry.id] = await DiaryPhotoStore.shared.data(named: entry.photoFilename) } }
        shareURL = try DiaryPDFExporter.makePDF(entries: selected, babyName: baby.name, options: .init(title: "\(baby.name)’s Baby Diary", includePhotos: includePhotos, accent: UIColor(baby.theme.accentColor)), photoData: photos)
    } catch { self.error = error.localizedDescription }; working = false } }
}

extension URL: @retroactive Identifiable { public var id: String { absoluteString } }
