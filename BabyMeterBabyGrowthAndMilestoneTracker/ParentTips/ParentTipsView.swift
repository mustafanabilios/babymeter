import SwiftUI
import SwiftData

struct ParentTipDashboardCard: View {
    let baby: Baby
    @Query private var activities: [ActivityRecord]; @Query private var memories: [PhotoMemory]; @Query private var checkIns: [DailyCheckIn]; @Query private var interactions: [TipInteraction]
    private var recommendation: ParentTipRecommendation? { ParentTipRecommendationService.recommend(context: ParentTipContextEngine.make(baby: baby, activities: activities, memories: memories, checkIns: checkIns), interactions: interactions) }
    var body: some View { if let recommendation { NavigationLink { ParentTipsView(baby: baby) } label: { HStack(spacing: 14) { Image(systemName: recommendation.tip.category.icon).font(.title2).foregroundStyle(baby.theme.accentColor).frame(width: 42, height: 42).background(baby.theme.accentColor.opacity(0.14), in: Circle()); VStack(alignment: .leading, spacing: 4) { Text("Parent Tips").font(.bmBodyMedium(13)).foregroundStyle(baby.theme.accentColor); Text(recommendation.tip.title).font(.bmHeading(17)).foregroundStyle(BMColor.textPrimary); Text("Gentle ideas, chosen for today").font(.bmBody(13)).foregroundStyle(BMColor.textSecondary) }; Spacer(); Image(systemName: "chevron.forward") }.padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card)) }.buttonStyle(.plain) } }
}

struct ParentTipsView: View {
    let baby: Baby
    @Environment(\.modelContext) private var context
    @Query private var activities: [ActivityRecord]; @Query private var memories: [PhotoMemory]; @Query private var checkIns: [DailyCheckIn]; @Query private var interactions: [TipInteraction]
    @State private var category: ParentTipCategory?; @State private var showHow = false
    private var recommendation: ParentTipRecommendation? { ParentTipRecommendationService.recommend(context: ParentTipContextEngine.make(baby: baby, activities: activities, memories: memories, checkIns: checkIns), interactions: interactions) }
    private var ageTips: [ParentTip] { let age = AgeFormatter.ageInMonths(for: baby.dateOfBirth); return ParentTipCatalog.all.filter { $0.applies(at: age) && (category == nil || $0.category == category) } }
    private var saved: [ParentTip] { ParentTipCatalog.all.filter { tip in interactions.contains { $0.babyID == baby.id && $0.tipID == tip.id && $0.savedAt != nil } } }
    var body: some View {
        ScrollView { LazyVStack(alignment: .leading, spacing: 18) {
            Text("Small, pressure-free ideas for everyday moments.").font(.bmBody()).foregroundStyle(BMColor.textSecondary)
            if let recommendation { sectionTitle("Today’s tip"); todayCard(recommendation).task { try? TipInteractionStore.record(.shown, tipID: recommendation.tip.id, baby: baby, in: context) } }
            ScrollView(.horizontal, showsIndicators: false) { HStack { filterButton("For you", nil); ForEach(ParentTipCategory.allCases.filter { $0 != .forYou }) { filterButton($0.title, $0) } } }
            if !saved.isEmpty { sectionTitle("Saved"); ForEach(saved) { ideaCard($0) } }
            sectionTitle("More Ideas"); ForEach(ageTips.filter { $0.id != recommendation?.tip.id }) { ideaCard($0) }
            if saved.isEmpty { Text("Save any idea you’d like to find here later.").font(.bmBody(12)).foregroundStyle(BMColor.textSecondary) }
            Button("How tips are chosen") { showHow = true }.foregroundStyle(baby.theme.accentColor)
            Text("Parent Tips are educational, not medical advice. Follow your child’s cues and ask their clinician about concerns or adaptations.").font(.bmBody(12)).foregroundStyle(BMColor.textSecondary)
        }.padding() }.background(BMColor.background).navigationTitle("Parent Tips").sheet(isPresented: $showHow) { HowTipsAreChosenView() }
    }
    private func todayCard(_ item: ParentTipRecommendation) -> some View { VStack(alignment: .leading, spacing: 10) { Label(item.tip.category.title, systemImage: item.tip.category.icon).foregroundStyle(baby.theme.accentColor); Text(item.tip.title).font(.bmHeading(22)); Text(item.tip.purpose).font(.bmBody()).foregroundStyle(BMColor.textSecondary).lineLimit(3); Label(item.tip.effort.title, systemImage: "clock").font(.bmBody(12)); NavigationLink("Try this idea") { ParentTipDetailView(tip: item.tip, baby: baby) }.buttonStyle(.borderedProminent).tint(baby.theme.accentColor); Button("Not for me today") { try? TipInteractionStore.record(.dismiss, tipID: item.tip.id, baby: baby, in: context) }.font(.bmBody(13)) }.padding().frame(maxWidth: .infinity, alignment: .leading).background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card)) }
    private func ideaCard(_ tip: ParentTip) -> some View { HStack(alignment: .top) { NavigationLink { ParentTipDetailView(tip: tip, baby: baby) } label: { VStack(alignment: .leading, spacing: 4) { Text(tip.title).font(.bmBodyMedium()).foregroundStyle(BMColor.textPrimary); Text(tip.purpose).font(.bmBody(13)).foregroundStyle(BMColor.textSecondary).lineLimit(2); Text("\(tip.category.title) · \(tip.effort.title)").font(.bmBody(12)).foregroundStyle(BMColor.textSecondary) } }; Spacer(); Button { try? TipInteractionStore.record(.save, tipID: tip.id, baby: baby, in: context) } label: { Image(systemName: isSaved(tip) ? "bookmark.fill" : "bookmark") }.accessibilityLabel("Save tip") }.padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.control)) }
    private func isSaved(_ tip: ParentTip) -> Bool { interactions.contains { $0.babyID == baby.id && $0.tipID == tip.id && $0.savedAt != nil } }
    private func sectionTitle(_ text: String) -> some View { Text(text).font(.bmHeading(20)) }
    private func filterButton(_ title: String, _ value: ParentTipCategory?) -> some View { Button(title) { category = value }.buttonStyle(.borderedProminent).tint(category == value ? baby.theme.accentColor : BMColor.textSecondary.opacity(0.25)) }
}

private struct HowTipsAreChosenView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { NavigationStack { List { Section("What may be used") { Text("Age range, recognized milestone states, recent saved or tried activities, Memory metadata, Check-in dates and moment types, and tip history.") }; Section("What is never used") { Text("We never read Memory titles or notes, Check-in prompts or notes, or diary content. Everything stays on this device.") }; Section("A gentle suggestion") { Text("Recommendations do not assess development. Medical conditions never change ranking; you can adapt any idea with your clinician.") } }.navigationTitle("How tips are chosen").toolbar { Button("Done") { dismiss() } } } }
}

