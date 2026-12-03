import SwiftUI
import SwiftData

struct CheckInHistoryView: View {
    let baby: Baby
    @Query(sort: \DailyCheckIn.localDay, order: .reverse) private var all: [DailyCheckIn]
    private var items: [DailyCheckIn] { DailyCheckInStore.scoped(all, babyID: baby.id) }
    private var groups: [(Date, [DailyCheckIn])] {
        Dictionary(grouping: items) { Calendar.current.dateInterval(of: .month, for: $0.localDay)?.start ?? $0.localDay }
            .sorted { $0.key > $1.key }
    }
    var body: some View {
        Group {
            if items.isEmpty { ContentUnavailableView("No check-ins yet", systemImage: "sun.max", description: Text("A tiny moment from today can become a lovely memory later.")) }
            else { List { ForEach(groups, id: \.0) { month, entries in Section(month.formatted(.dateTime.month(.wide).year())) { ForEach(entries) { entry in NavigationLink { DailyCheckInEditor(baby: baby, checkIn: entry) } label: { CheckInHistoryRow(entry: entry, tint: baby.theme.accentColor) } } } } } }
        }.navigationTitle("Check-in History")
    }
}

private struct CheckInHistoryRow: View {
    let entry: DailyCheckIn
    let tint: Color
    @State private var image: UIImage?
    var body: some View {
        HStack(spacing: 12) {
            Group { if let image { Image(uiImage: image).resizable().scaledToFill() } else { Image(systemName: "heart.text.square").foregroundStyle(tint) } }
                .frame(width: 54, height: 54).background(tint.opacity(0.12)).clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading) { Text(entry.localDay.formatted(date: .abbreviated, time: .omitted)).font(.headline); Text(entry.note.isEmpty ? entry.prompt : entry.note).font(.subheadline).foregroundStyle(.secondary).lineLimit(2) }
        }.task(id: entry.photoFilename) { image = await MemoryPhotoStore.shared.thumbnail(named: entry.photoFilename, legacy: Data(), maxPixels: 180) }
    }
}
