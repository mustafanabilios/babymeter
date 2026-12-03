import SwiftUI
import SwiftData

struct ContextualActivityCard: View {
    let activity: Activity
    let baby: Baby
    let isRelevant: Bool
    let hasAnother: Bool
    let onAnother: () -> Void
    let onDone: () -> Void
    @Environment(\.modelContext) private var context
    @Query private var records: [ActivityRecord]
    private var record: ActivityRecord? { records.first { $0.babyID == baby.id && $0.activityID == activity.id } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Activity for today").font(.bmHeading(18))
            Label(activity.title, systemImage: activity.icon).font(.bmBodyMedium(15))
            Text("\(activity.ageBand.label) · \(activity.domain.title) · \(activity.duration)").font(.caption).foregroundStyle(BMColor.textSecondary)
            Text(isRelevant ? "Relevant to the current age range" : "A general play idea").font(.bmBody(12)).foregroundStyle(BMColor.textSecondary)
            HStack { NavigationLink("Open") { ActivityDetailView(activity: activity, baby: baby) }; Spacer(); Button(record?.isSaved == true ? "Saved" : "Save") { try? ActivityStore.setSaved(record?.isSaved != true, activityID: activity.id, babyID: baby.id, in: context) } }
            HStack { Button("Not today", role: .cancel) { onAnother() }; if hasAnother { Button("Show another") { onAnother() } }; Button("Done") { try? ActivityStore.setTried(true, activityID: activity.id, babyID: baby.id, in: context); onDone() }.buttonStyle(.borderedProminent).tint(baby.theme.accentColor) }
                .font(.bmBodyMedium(12))
        }.padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card))
    }
}

struct ContextualParentTipCard: View {
    let recommendation: ParentTipRecommendation
    let baby: Baby
    let onDismiss: () -> Void
    @Environment(\.modelContext) private var context
    @Query private var interactions: [TipInteraction]
    private var saved: Bool { interactions.first { $0.babyID == baby.id && $0.tipID == recommendation.tip.id }?.savedAt != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("A tip for today").font(.bmHeading(18))
            Text(recommendation.tip.title).font(.bmBodyMedium(15))
            Text(recommendation.reason).font(.bmBody(13)).foregroundStyle(BMColor.textSecondary)
            HStack { NavigationLink("Read") { ParentTipDetailView(tip: recommendation.tip, baby: baby).onAppear { record(.shown) } }; Button(saved ? "Saved" : "Save") { record(.save) }; Button("Not relevant") { record(.dismiss); onDismiss() } }.font(.bmBodyMedium(12))
            NavigationLink { AskNurseView(baby: baby, initialQuestion: "How could this idea fit my baby: \(recommendation.tip.title)?") } label: { Label("Ask about this", systemImage: "stethoscope") }.simultaneousGesture(TapGesture().onEnded { record(.shown) })
        }.padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card))
    }
    private func record(_ action: TipInteractionStore.Action) { try? TipInteractionStore.record(action, tipID: recommendation.tip.id, baby: baby, in: context) }
}
