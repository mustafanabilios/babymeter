import SwiftUI
import SwiftData

struct ParentTipDetailView: View {
    let tip: ParentTip; let baby: Baby
    @Environment(\.modelContext) private var context
    @Query private var interactions: [TipInteraction]
    private var interaction: TipInteraction? { interactions.first { $0.babyID == baby.id && $0.tipID == tip.id } }
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 18) {
            Label(tip.category.title, systemImage: tip.category.icon).foregroundStyle(baby.theme.accentColor)
            Text(tip.title).font(.bmHeading(28)); Text(tip.purpose).font(.bmBody()).foregroundStyle(BMColor.textSecondary)
            callout("Why this may be useful", tip.purpose, "heart.fill")
            VStack(alignment: .leading, spacing: 10) { Text("Try this").font(.bmHeading(20)); ForEach(Array(tip.steps.enumerated()), id: \.offset) { Text("\($0.offset + 1). \($0.element)").font(.bmBody()) } }
            callout("What to notice", tip.observation, "eye.fill")
            callout("Make it easier", tip.easier, "arrow.down.right.circle")
            callout("When to try again", tip.retry, "arrow.clockwise")
            if !tip.safety.isEmpty { callout("Safety", tip.safety, "checkmark.shield.fill") }
            if let activity = ParentTipCatalog.activity(for: tip) { NavigationLink { ActivityDetailView(activity: activity, baby: baby) } label: { Label("Open related activity", systemImage: "figure.play") } }
            if ParentTipCatalog.milestone(for: tip) != nil { NavigationLink { MilestoneProgressPage(baby: baby) } label: { Label("View milestone progress", systemImage: "chart.line.uptrend.xyaxis") } }
            action("Save tip", interaction?.savedAt == nil ? "bookmark" : "bookmark.fill", .save)
            action("Mark as tried", "checkmark.circle", .tried)
            action("Not for me today", "xmark.circle", .dismiss)
            Text("These actions only update tip history. Context links are read-only and never change milestones, activities, Memories, or Check-ins.").font(.bmBody(11)).foregroundStyle(BMColor.textSecondary)
        }.padding() }.background(BMColor.background).navigationTitle("Tip").navigationBarTitleDisplayMode(.inline)
    }
    private func callout(_ title: String, _ text: String, _ icon: String) -> some View { VStack(alignment: .leading, spacing: 7) { Label(title, systemImage: icon).font(.bmBodyMedium()).foregroundStyle(baby.theme.accentColor); Text(text).font(.bmBody()) }.padding().frame(maxWidth: .infinity, alignment: .leading).background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.control)) }
    private func action(_ title: String, _ icon: String, _ kind: TipInteractionStore.Action) -> some View { Button { try? TipInteractionStore.record(kind, tipID: tip.id, baby: baby, in: context) } label: { Label(title, systemImage: icon).frame(maxWidth: .infinity) }.buttonStyle(.bordered).tint(baby.theme.accentColor) }
}

#Preview("No context · Light") {
    NavigationStack { ParentTipDetailView(tip: ParentTipCatalog.all[0], baby: Baby(name: "Mia", sex: "female", dateOfBirth: .now)) }
        .modelContainer(for: [Baby.self, TipInteraction.self], inMemory: true)
}

#Preview("Memory idea · Dark") {
    NavigationStack { ParentTipDetailView(tip: ParentTipCatalog.all.first { $0.category == .memories }!, baby: Baby(name: "Mia", sex: "female", dateOfBirth: .now)) }
        .modelContainer(for: [Baby.self, TipInteraction.self], inMemory: true)
        .preferredColorScheme(.dark)
}

#Preview("Long title · Accessibility") {
    let base = ParentTipCatalog.all[0]
    let long = ParentTip(id: "preview-long", title: "Share a quiet face-to-face pause whenever the moment feels comfortable", category: base.category, effort: .whenever, minimumMonths: 0, maximumMonths: 3, purpose: base.purpose, steps: base.steps, observation: base.observation, easier: base.easier, retry: base.retry, safety: base.safety, activityID: nil, milestoneID: nil)
    NavigationStack { ParentTipDetailView(tip: long, baby: Baby(name: "Mia", sex: "female", dateOfBirth: .now)) }
        .modelContainer(for: [Baby.self, TipInteraction.self], inMemory: true)
        .environment(\.dynamicTypeSize, .accessibility3)
}
