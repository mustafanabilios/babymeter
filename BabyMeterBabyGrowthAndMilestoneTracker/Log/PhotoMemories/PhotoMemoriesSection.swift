import SwiftUI
import SwiftData

struct PhotoMemoriesSection: View {
    @Bindable var baby: Baby
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Memories").font(.bmHeading(18)).foregroundStyle(BMColor.textPrimary)
            NavigationLink { MemoriesView(baby: baby) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "photo.stack.fill").font(.title2).foregroundStyle(baby.theme.accentColor)
                    VStack(alignment: .leading) {
                        Text(baby.photoMemories.isEmpty ? "Start a keepsake collection" : "\(baby.photoMemories.count) memories").font(.bmBodyMedium(15)).foregroundStyle(BMColor.textPrimary)
                        Text("Photos, notes, favorites, and little moments").font(.bmBody(12)).foregroundStyle(BMColor.textSecondary)
                    }
                    Spacer(); Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                }.padding(16).background(BMColor.cardBackground).clipShape(RoundedRectangle(cornerRadius: BMRadius.card))
            }.buttonStyle(.plain)
        }
    }
}

struct MemoriesView: View {
    @Bindable var baby: Baby
    @Environment(\.modelContext) private var context
    @State private var search = ""
    @State private var category: MemoryCategory = .all
    @State private var newest = true
    @State private var showAdd = false
    @State private var selected: PhotoMemory?
    @State private var editing: PhotoMemory?
    @State private var deleting: PhotoMemory?
    private var memories: [PhotoMemory] { MemoryStore.filtered(baby.photoMemories, babyID: baby.id, filter: .init(search: search, category: category, newestFirst: newest)) }
    private var featured: PhotoMemory? { MemoryStore.filtered(baby.photoMemories, babyID: baby.id, filter: .init()).first }
    private var grouped: [(String, [PhotoMemory])] {
        Dictionary(grouping: memories) { $0.date.formatted(.dateTime.month(.wide).year()) }
            .map { ($0.key, $0.value) }.sorted { ($0.1.first?.date ?? .distantPast) > ($1.1.first?.date ?? .distantPast) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Memories").font(.bmHeading(30))
                    Text("Keep the stories, firsts, and funny moments you’ll want to remember.").foregroundStyle(BMColor.textSecondary)
                }
                if let featured { Text("Featured newest").font(.bmHeading(18)); card(featured) }
                filterBar
                if memories.isEmpty { ContentUnavailableView("No memories found", systemImage: "photo.on.rectangle", description: Text("Try a different search or filter.")) }
                ForEach(grouped, id: \.0) { month, entries in
                    Section { ForEach(entries) { card($0) } } header: { Text(month).font(.bmHeading(20)) }
                }
            }.padding(20)
        }
        .background(BMColor.background).navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Search memories, dates, and tags")
        .toolbar { Button { showAdd = true } label: { Label("Add Memory", systemImage: "plus") } }
        .sheet(isPresented: $showAdd) { AddMemorySheet(baby: baby) }
        .sheet(item: $editing) { AddMemorySheet(baby: baby, memory: $0) }
        .navigationDestination(item: $selected) { MemoryDetailView(baby: baby, memory: $0) }
        .confirmationDialog("Delete this memory?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete Memory", role: .destructive) { deleteConfirmed() }
        } message: { Text("This cannot be undone.") }
    }

    private func card(_ memory: PhotoMemory) -> some View {
        MemoryCard(memory: memory, dateOfBirth: baby.dateOfBirth)
            .onTapGesture { selected = memory }
            .contextMenu {
                Button(memory.isFavorite ? "Remove Favorite" : "Favorite", systemImage: memory.isFavorite ? "heart.slash" : "heart") { memory.isFavorite.toggle(); try? context.save() }
                Button("Edit", systemImage: "pencil") { editing = memory }
                Button("Delete", systemImage: "trash", role: .destructive) { deleting = memory }
            }
    }
    private var filterBar: some View {
        VStack(alignment: .leading) {
            ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(MemoryCategory.allCases, id: \.self) { value in Button(value.title) { category = value }.buttonStyle(.borderedProminent).tint(category == value ? baby.theme.accentColor : .gray.opacity(0.35)) } } }
            Menu { Button("Newest first") { newest = true }; Button("Oldest first") { newest = false } } label: { Label(newest ? "Newest first" : "Oldest first", systemImage: "arrow.up.arrow.down") }
        }
    }
    private func deleteConfirmed() {
        guard let memory = deleting else { return }; let file = memory.photoFilename
        context.delete(memory); try? context.save(); deleting = nil
        Task { await MemoryPhotoStore.shared.delete(file) }
    }
}

struct MemoryCard: View {
    let memory: PhotoMemory
    let dateOfBirth: Date
    @State private var image: UIImage?
    var body: some View {
        HStack(spacing: 12) {
            Group { if let image { Image(uiImage: image).resizable().scaledToFill() } else { Image(systemName: "text.quote").font(.title).foregroundStyle(BMColor.lavender) } }
                .frame(width: 92, height: 92).background(BMColor.lavender.opacity(0.12)).clipped().clipShape(RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 5) {
                HStack { Text(memory.title ?? AgeFormatter.label(for: dateOfBirth, on: memory.date)).font(.bmBodyMedium(15)); if memory.isFavorite { Image(systemName: "heart.fill").foregroundStyle(BMColor.coral) } }
                Text("\(memory.date.formatted(date: .abbreviated, time: .omitted)) · \(AgeFormatter.label(for: dateOfBirth, on: memory.date))").font(.caption).foregroundStyle(.secondary)
                if let note = memory.note { Text(note).font(.bmBody(13)).foregroundStyle(BMColor.textSecondary).lineLimit(3) }
            }; Spacer()
        }.padding(12).background(BMColor.cardBackground).clipShape(RoundedRectangle(cornerRadius: BMRadius.card))
        .task { image = await MemoryPhotoStore.shared.thumbnail(named: memory.photoFilename, legacy: memory.photoData) }
        .accessibilityElement(children: .combine)
    }
}
