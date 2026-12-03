import SwiftUI

struct GrowthStoryExportPreview: View {
    let babyName: String
    let range: GrowthStoryRange
    let items: [GrowthStoryItem]
    @Environment(\.dismiss) private var dismiss
    private var text: String { GrowthStoryRangeService.exportText(babyName: babyName, items: items, range: range) }

    var body: some View {
        NavigationStack {
            ScrollView { Text(text).frame(maxWidth: .infinity, alignment: .leading).padding(24) }
                .navigationTitle("Export Preview")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                    ToolbarItem(placement: .primaryAction) { ShareLink(item: text) { Label("Share", systemImage: "square.and.arrow.up") }.simultaneousGesture(TapGesture().onEnded { LocalAnalyticsTracker().track("export_completed", properties: [:]) }) }
                }
        }
    }
}
