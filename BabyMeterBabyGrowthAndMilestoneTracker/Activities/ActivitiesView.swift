import SwiftUI
import SwiftData

struct ActivitiesView: View {
    let baby: Baby
    @Query private var records: [ActivityRecord]
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var band: AgeBand
    @State private var filter: ActivityFilter?
    @State private var selected: Activity?
    @State private var showSources = false
    init(baby: Baby) { self.baby = baby; _band = State(initialValue: .band(for: AgeFormatter.ageInMonths(for: baby.dateOfBirth))) }
    private var savedIDs: Set<String> { Set(records.filter { $0.babyID == baby.id && $0.isSaved }.map(\.activityID)) }
    private var items: [Activity] { ActivityCatalog.activities(band: band, filter: filter) }
    private var savedItems: [Activity] { ActivityCatalog.all.filter { savedIDs.contains($0.id) } }
    var body: some View {
        NavigationStack { ScrollView { LazyVStack(alignment: .leading, spacing: 20) {
            header; agePicker; dailyIdea; filters
            Text("activity.greatForAge").font(.bmHeading(22))
            activityGrid(items)
            noticeCard
            savedSection
            safetyGuidance
            footer
        }.padding() }.background(BMColor.background).navigationTitle("activity.title")
        .sheet(item: $selected) { ActivityDetailView(activity: $0, baby: baby) }
        .sheet(isPresented: $showSources) { ActivitySourcesView() } }
    }
    private var header: some View { VStack(alignment: .leading, spacing: 5) { Text(String(format: String(localized: "activity.header"), baby.name)).font(.bmHeading(26)); Text(AgeFormatter.label(for: baby.dateOfBirth)).font(.bmBodyMedium()).foregroundStyle(baby.theme.accentColor); Text("activity.supportive").font(.bmBody()).foregroundStyle(BMColor.textSecondary) } }
    private var agePicker: some View { ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(AgeBand.allCases) { item in Button(item.label) { withAnimation(reduceMotion ? nil : .easeInOut) { band = item } }.buttonStyle(.borderedProminent).tint(band == item ? baby.theme.accentColor : BMColor.textSecondary.opacity(0.45)) } } } }
    @ViewBuilder private var dailyIdea: some View { if let idea = ActivityCatalog.daily(for: baby.id, from: ActivityCatalog.activities(band: .band(for: AgeFormatter.ageInMonths(for: baby.dateOfBirth)))) { VStack(alignment: .leading, spacing: 10) { HStack { Label("activity.today", systemImage: idea.icon).font(.bmBodyMedium()); Spacer(); saveButton(idea) }; Text(idea.title).font(.bmHeading(21)); Text(idea.domains.map(\.title).joined(separator: " · ") + " · " + idea.duration).font(.caption); Text(idea.summary); Button("activity.try", systemImage: "play.fill") { selected = idea }.buttonStyle(.borderedProminent) }.padding().frame(maxWidth: .infinity, alignment: .leading).background(baby.theme.gradient.opacity(0.25), in: RoundedRectangle(cornerRadius: BMRadius.card)) } }
    private var filters: some View { ScrollView(.horizontal, showsIndicators: false) { HStack { chip(nil, "activity.filter.all"); ForEach(ActivityFilter.allCases) { chip($0, $0.title) } } } }
    private func chip(_ value: ActivityFilter?, _ title: String) -> some View { Button(title) { filter = value }.buttonStyle(.bordered).tint(filter == value ? baby.theme.accentColor : BMColor.textSecondary) }
    private func activityGrid(_ values: [Activity]) -> some View { LazyVGrid(columns: [GridItem(.adaptive(minimum: 280, maximum: 500), spacing: 12)], spacing: 12) { ForEach(values) { item in ActivityCard(activity: item, saved: savedIDs.contains(item.id), accent: baby.theme.accentColor, save: { toggleSave(item) }, action: { selected = item }) } } }
    private var noticeCard: some View { VStack(alignment: .leading, spacing: 9) { Label("activity.notice.title", systemImage: "eye.fill").font(.bmBodyMedium()); Text("activity.notice.body").foregroundStyle(BMColor.textSecondary); NavigationLink("activity.notice.link") { MilestoneProgressPage(baby: baby) } }.padding().frame(maxWidth: .infinity, alignment: .leading).background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card)) }
    private var savedSection: some View { VStack(alignment: .leading, spacing: 10) { Text("activity.savedSection").font(.bmHeading(22)); if savedItems.isEmpty { Label("activity.savedEmpty", systemImage: "bookmark").foregroundStyle(BMColor.textSecondary).padding(.vertical) } else { activityGrid(savedItems) } } }
    private var safetyGuidance: some View { Text("activity.safety.full").font(.footnote).foregroundStyle(BMColor.textSecondary).padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.control)) }
    private var footer: some View { VStack(alignment: .leading, spacing: 10) { Text("activity.disclaimer").font(.footnote).foregroundStyle(BMColor.textSecondary); Button("activity.sources") { showSources = true } }.padding(.bottom) }
    private func saveButton(_ item: Activity) -> some View { Button { toggleSave(item) } label: { Image(systemName: savedIDs.contains(item.id) ? "bookmark.fill" : "bookmark") }.accessibilityLabel(savedIDs.contains(item.id) ? "activity.unsave" : "activity.save") }
    private func toggleSave(_ item: Activity) { try? ActivityStore.setSaved(!savedIDs.contains(item.id), activityID: item.id, babyID: baby.id, in: context) }
}

private struct ActivitySourcesView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View { NavigationStack { List { Section("activity.sources") { Link("activity.source.cdc", destination: URL(string: "https://www.cdc.gov/act-early/milestones/index.html")!); Link("activity.source.aap", destination: URL(string: "https://publications.aap.org/pediatrics/article/142/3/e20182058/38649/The-Power-of-Play-A-Pediatric-Role-in-Enhancing")!); Link("activity.source.who", destination: URL(string: "https://www.who.int/publications/i/item/9789241550536")!) }; Section { Text("activity.sheetDisclaimer") } }.navigationTitle("activity.sources").toolbar { Button("common.done") { dismiss() } } } }
}

#Preview("0–2 months") { ActivitiesView(baby: .preview(monthsOld: 1, themeID: "peach")) }
#Preview("7 months") { ActivitiesView(baby: .preview(monthsOld: 7, themeID: "ocean")) }
#Preview("18 months RTL") { ActivitiesView(baby: .preview(monthsOld: 18, themeID: "lavender")).environment(\.layoutDirection, .rightToLeft) }
#Preview("3 years accessibility") { ActivitiesView(baby: .preview(monthsOld: 36, themeID: "sage")).environment(\.dynamicTypeSize, .accessibility2) }

private extension Baby {
    static func preview(monthsOld: Int, themeID: String) -> Baby { let baby = Baby(name: "Mia", sex: "female", dateOfBirth: Calendar.current.date(byAdding: .month, value: -monthsOld, to: .now)!); baby.themeID = themeID; return baby }
}
