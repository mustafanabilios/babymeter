import SwiftUI
import SwiftData

struct GrowthStoryView: View {
    @Bindable var baby: Baby
    @Query private var timelineMoments: [TimelineMoment]
    @Environment(\.dismiss) private var dismiss
    @State private var showAdd = false
    @State private var hero: UIImage?
    @State private var range: GrowthStoryRange = .all
    @State private var showExportPreview = false
    private var story: GrowthStory { GrowthStoryBuilder.build(baby: baby, moments: timelineMoments, migrationCompleted: timelineMoments.contains { $0.babyID == baby.id }) }
    private var rangedItems: [GrowthStoryItem] { GrowthStoryRangeService.items(story.items, range: range, birthDate: baby.dateOfBirth) }
    private var heroItem: GrowthStoryItem? { story.items.filter { $0.photoFilename != nil || !$0.legacyPhotoData.isEmpty }.last }
    private var kept: [GrowthStoryItem] {
        let memories = story.items.filter { $0.kind == .memory }
        return Array((memories.filter { $0.memory?.photoFilename != nil || !($0.memory?.photoData.isEmpty ?? true) } + memories.filter { $0.memory?.isFavorite == true } + memories.sorted { $0.date > $1.date }).reduce(into: [GrowthStoryItem]()) { result, item in if !result.contains(where: { $0.id == item.id }) { result.append(item) } }.prefix(6))
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                heroView
                Text("Dear Mom,").font(.bmHeading(24))
                Text("These are the moments you saved for \(baby.name), gathered in the order they happened. Every detail here comes from your memories and logged milestones.").font(.bmBody(16)).foregroundStyle(BMColor.textSecondary)
                Picker("Story range", selection: $range) { ForEach(GrowthStoryRange.allCases) { Text($0.title).tag($0) } }.pickerStyle(.menu)
                if rangedItems.isEmpty { emptyState } else {
                    Text("Our story so far").font(.bmHeading(24))
                    ForEach(rangedItems.filter { $0.kind == .memory }) { StoryTimelineCard(item: $0, baby: baby) }
                    let milestones = rangedItems.filter { $0.kind == .milestone }
                    if !milestones.isEmpty { Text("Milestones along the way").font(.bmHeading(24)); ForEach(milestones) { StoryTimelineCard(item: $0, baby: baby) } }
                    if !kept.isEmpty { Text("The moments we kept").font(.bmHeading(24)); ForEach(kept) { StoryTimelineCard(item: $0, baby: baby) } }
                    Text("Together, you’ve kept \(story.memoryCount) memories and logged \(story.milestoneCount) achieved milestones for \(baby.name).").font(.bmBody(16))
                }
                Button { showExportPreview = true; LocalAnalyticsTracker().track("export_started", properties: [:]) } label: { Label("Preview export", systemImage: "square.and.arrow.up") }.frame(maxWidth: .infinity)
                NavigationLink("View all memories") { MemoriesView(baby: baby) }.frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 8) { Text("Keep writing").font(.bmHeading(20)); Text("Add another real moment to \(baby.name)’s story.").foregroundStyle(BMColor.textSecondary); Button { showAdd = true } label: { Label("Add memory", systemImage: "plus.circle.fill") }.buttonStyle(.borderedProminent).tint(baby.theme.accentColor) }.padding().frame(maxWidth: .infinity, alignment: .leading).background(BMColor.cardBackground).clipShape(RoundedRectangle(cornerRadius: BMRadius.card))
                Button("Back") { dismiss() }.frame(maxWidth: .infinity)
            }.padding(20)
        }
        .background(BMColor.background).navigationTitle("Growth Story").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAdd) { AddMemorySheet(baby: baby) }
        .sheet(isPresented: $showExportPreview) { GrowthStoryExportPreview(babyName: baby.name, range: range, items: rangedItems) }
        .task { LocalAnalyticsTracker().track("growth_story_opened", properties: [:]); if let heroItem { hero = await MemoryPhotoStore.shared.thumbnail(named: heroItem.photoFilename, legacy: heroItem.legacyPhotoData, maxPixels: 1800) } }
    }

    private var heroView: some View {
        ZStack(alignment: .bottomLeading) {
            Group { if let hero { Image(uiImage: hero).resizable().scaledToFill() } else { baby.theme.gradient.overlay(Image(systemName: "book.pages.fill").font(.system(size: 54)).foregroundStyle(.white.opacity(0.75))) } }.frame(height: 280).frame(maxWidth: .infinity).clipped()
            Text("\(baby.name)’s Growth Story").font(.bmHeading(30)).foregroundStyle(.white).shadow(radius: 4).padding(20)
        }.clipShape(RoundedRectangle(cornerRadius: BMRadius.card))
    }
    private var emptyState: some View { ContentUnavailableView("Your story starts here", systemImage: "book.closed.fill", description: Text("Add a few more moments to begin your story.")) }
}

private struct StoryTimelineCard: View {
    let item: GrowthStoryItem
    let baby: Baby
    @State private var image: UIImage?
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.kind == .milestone ? "checkmark.seal.fill" : "photo.fill").foregroundStyle(baby.theme.accentColor).frame(width: 28)
            VStack(alignment: .leading, spacing: 5) {
                if let image { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240).frame(maxWidth: .infinity) }
                Text(item.title).font(.bmBodyMedium(16))
                Text("\(item.date.formatted(date: .abbreviated, time: .omitted)) · \(AgeFormatter.label(for: baby.dateOfBirth, on: item.date))").font(.caption).foregroundStyle(.secondary)
                if let detail = item.detail { Text(detail).font(.bmBody(14)).foregroundStyle(BMColor.textSecondary) }
            }
        }.padding(14).background(BMColor.cardBackground).clipShape(RoundedRectangle(cornerRadius: BMRadius.card)).accessibilityElement(children: .combine)
        .task { image = await MemoryPhotoStore.shared.thumbnail(named: item.photoFilename, legacy: item.legacyPhotoData) }
    }
}

#Preview("Sparse story") { NavigationStack { GrowthStoryView(baby: Baby(name: "Maya", sex: "female", dateOfBirth: .now)) } }
