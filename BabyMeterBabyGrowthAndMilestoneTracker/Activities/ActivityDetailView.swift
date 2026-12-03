import SwiftUI
import SwiftData

struct ActivityDetailView: View {
    let activity: Activity; let baby: Baby
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var records: [ActivityRecord]
    @State private var showTried = false
    private var record: ActivityRecord? { records.first { $0.babyID == baby.id && $0.activityID == activity.id } }
    var body: some View {
        NavigationStack {
            ScrollView { VStack(alignment: .leading, spacing: 20) {
                Label(activity.duration, systemImage: activity.icon).foregroundStyle(baby.theme.accentColor)
                Text(activity.summary).font(.bmBody()).foregroundStyle(BMColor.textSecondary)
                callout("activity.detail.why", activity.whyItHelps, "heart.fill")
                section("activity.detail.materials", activity.materials)
                section("activity.detail.steps", activity.steps)
                callout("activity.detail.notice", activity.whatToNotice, "eye.fill")
                callout("activity.detail.easier", activity.easierVariation, "minus.circle")
                callout("activity.detail.harder", activity.harderVariation, "plus.circle")
                callout("activity.detail.safety", activity.safetyNote, "checkmark.shield.fill")
                NavigationLink { MilestoneProgressPage(baby: baby) } label: { Label("activity.related", systemImage: "point.topleft.down.to.point.bottomright.curvepath").frame(maxWidth: .infinity).padding().background(baby.theme.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: BMRadius.control)) }
            }.padding() }.background(BMColor.background).navigationTitle(activity.title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("common.done") { dismiss() } }; ToolbarItemGroup(placement: .bottomBar) { Button { toggleSaved() } label: { Label(record?.isSaved == true ? "activity.saved" : "activity.save", systemImage: record?.isSaved == true ? "bookmark.fill" : "bookmark") }; Spacer(); Button { toggleTried() } label: { Label(record?.isTried == true ? "activity.tried" : "activity.markTried", systemImage: record?.isTried == true ? "checkmark.circle.fill" : "checkmark.circle") } } }
            .alert("activity.tried.confirm.title", isPresented: $showTried) { Button("common.ok", role: .cancel) {} } message: { Text("activity.tried.confirm.message") }
        }
    }
    private func section(_ title: LocalizedStringKey, _ rows: [String]) -> some View { VStack(alignment: .leading, spacing: 9) { Text(title).font(.bmHeading(20)); ForEach(Array(rows.enumerated()), id: \.offset) { index, row in Text("\(index + 1). \(row)").font(.bmBody()) } } }
    private func callout(_ title: LocalizedStringKey, _ text: String, _ icon: String) -> some View { VStack(alignment: .leading, spacing: 8) { Label(title, systemImage: icon).font(.bmBodyMedium()).foregroundStyle(baby.theme.accentColor); Text(text).font(.bmBody()) }.padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.control)) }
    private func toggleSaved() { try? ActivityStore.setSaved(!(record?.isSaved ?? false), activityID: activity.id, babyID: baby.id, in: context) }
    private func toggleTried() { let newValue = !(record?.isTried ?? false); try? ActivityStore.setTried(newValue, activityID: activity.id, babyID: baby.id, in: context); showTried = newValue }
}
