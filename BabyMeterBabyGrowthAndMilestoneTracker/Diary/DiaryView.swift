import SwiftUI
import SwiftData

struct DiaryView: View {
    let baby: Baby
    @Query private var allEntries: [DiaryEntry]
    @AppStorage("diarySort") private var sortRaw = DiarySort.newest.rawValue
    @Environment(\.modelContext) private var context
    @State private var search = ""
    @State private var filter = DiaryHomeFilter.all
    @State private var adding = false
    @State private var exporting = false

    private var sort: DiarySort { DiarySort(rawValue: sortRaw) ?? .newest }
    private var babyEntries: [DiaryEntry] { allEntries.filter { $0.babyID == baby.id } }
    private var activeFilter: DiaryFilter { DiaryStore.filter(for: filter, search: search) }
    private var shown: [DiaryEntry] { DiaryStore.filtered(allEntries, babyID: baby.id, filter: activeFilter, sort: sort) }
    private var hasActiveFilter: Bool { filter != .all || !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var groups: [(String, [DiaryEntry])] {
        Dictionary(grouping: shown) { $0.date.formatted(.dateTime.month(.wide).year()) }
            .map { ($0.key, $0.value) }.sorted { ($0.1.first?.date ?? .distantPast) > ($1.1.first?.date ?? .distantPast) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                hero
                controls
                if shown.isEmpty { emptyState } else { ForEach(groups, id: \.0) { section($0.0, entries: $0.1) } }
                Label("Your diary is private and stays on this device unless you choose to export or share it.", systemImage: "lock.fill")
                    .font(.caption).foregroundStyle(BMColor.textSecondary).frame(maxWidth: .infinity).padding(.top, 8)
            }.padding(20)
        }
        .background(BMColor.background).navigationTitle("Baby Diary")
        .searchable(text: $search, prompt: "Search memories")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { exporting = true } label: { Image(systemName: "square.and.arrow.up") }.disabled(babyEntries.isEmpty).accessibilityLabel("Export diary") } }
        .sheet(isPresented: $adding) { DiaryEditorView(baby: baby) }
        .sheet(isPresented: $exporting) { DiaryExportView(entries: babyEntries, filteredEntries: shown, filterIsActive: hasActiveFilter, baby: baby) }
        .tint(baby.theme.accentColor)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(baby.name)’s little moments").font(.bmHeading(26)).foregroundStyle(.white)
            Text("Keep the stories, firsts, and funny moments you’ll want to remember.").font(.bmBody(15)).foregroundStyle(.white.opacity(0.9))
            Button { adding = true } label: { Label("Add a memory", systemImage: "plus").frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(baby.theme.accentColor)
        }.padding(20).background(baby.theme.gradient, in: RoundedRectangle(cornerRadius: BMRadius.card))
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(DiaryHomeFilter.allCases) { option in Button(option.label) { filter = option }.buttonStyle(.borderedProminent).tint(filter == option ? baby.theme.accentColor : BMColor.cardBackground).foregroundStyle(filter == option ? .white : BMColor.textPrimary) } } }
            HStack { Spacer(); Menu { ForEach(DiarySort.allCases) { option in Button { sortRaw = option.rawValue } label: { if option == sort { Label(option.label, systemImage: "checkmark") } else { Text(option.label) } } } } label: { Label(sort.label, systemImage: "arrow.up.arrow.down") } }
        }.accessibilityLabel("Diary filters and sorting")
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(babyEntries.isEmpty ? "Your story starts here" : "No memories found", systemImage: "book.pages")
        } description: {
            Text(babyEntries.isEmpty ? "Save the little moments you want to remember." : "Try a different search or filter.")
        } actions: {
            if babyEntries.isEmpty { Button("Add your first memory") { adding = true }.buttonStyle(.borderedProminent) }
            else { Button("Clear filters") { search = ""; filter = .all } }
        }
    }
    private func section(_ title: String, entries: [DiaryEntry]) -> some View {
        VStack(alignment: .leading, spacing: 10) { Text(title).font(.bmHeading(18)); ForEach(entries) { entry in NavigationLink { DiaryDetailView(entry: entry, baby: baby) } label: { DiaryMemoryRow(entry: entry, accent: baby.theme.accentColor) }.buttonStyle(.plain) } }
    }
}

private struct DiaryMemoryRow: View {
    @Bindable var entry: DiaryEntry
    let accent: Color
    @Environment(\.modelContext) private var context
    @State private var image: UIImage?
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group { if let image { Image(uiImage: image).resizable().scaledToFill() } else { Image(systemName: "book.closed.fill").foregroundStyle(accent).frame(maxWidth: .infinity, maxHeight: .infinity).background(accent.opacity(0.1)) } }.frame(width: 68, height: 68).clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 5) { Text(entry.title).font(.bmBodyMedium()); Text(entry.date.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(BMColor.textSecondary); Text(entry.body).font(.bmBody(13)).foregroundStyle(BMColor.textSecondary).lineLimit(2); if !entry.tags.isEmpty { Text(entry.tags.prefix(3).map { "#\($0)" }.joined(separator: "  ")).font(.caption).foregroundStyle(accent) } }
            Spacer()
            Button { entry.isFavorite.toggle(); entry.updatedAt = .now; try? context.save() } label: { Image(systemName: entry.isFavorite ? "heart.fill" : "heart").foregroundStyle(accent) }.buttonStyle(.plain).accessibilityLabel(entry.isFavorite ? "Remove from favorites" : "Add to favorites")
        }.padding(14).background(BMColor.cardBackground).clipShape(RoundedRectangle(cornerRadius: BMRadius.control)).task { if let data = await DiaryPhotoStore.shared.data(named: entry.photoFilename) { image = UIImage(data: data) } }
    }
}

#Preview("Empty") { NavigationStack { DiaryView(baby: Baby(name: "Mia", sex: "female", dateOfBirth: .now)) }.modelContainer(for: [Baby.self, DiaryEntry.self], inMemory: true) }
