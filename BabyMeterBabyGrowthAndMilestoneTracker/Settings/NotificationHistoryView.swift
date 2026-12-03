import SwiftUI
import SwiftData

struct NotificationHistoryView: View {
    let babyID: UUID
    @Query(sort: \NotificationHistoryItem.createdAt, order: .reverse) private var items: [NotificationHistoryItem]
    @Environment(\.modelContext) private var context
    private var visible: [NotificationHistoryItem] { items.filter { $0.babyID == nil || $0.babyID == babyID } }

    var body: some View {
        List {
            if visible.isEmpty { ContentUnavailableView("No notification history", systemImage: "bell.slash", description: Text("Gentle reminders will appear here after they are recorded.")) }
            ForEach(visible) { item in
                VStack(alignment: .leading, spacing: 5) {
                    HStack { Text(item.title).font(.headline); Spacer(); if item.readAt == nil { Circle().fill(.tint).frame(width: 8, height: 8) } }
                    Text(item.message).font(.subheadline).foregroundStyle(.secondary)
                    Text(item.createdAt, style: .relative).font(.caption).foregroundStyle(.secondary)
                }.contentShape(Rectangle()).onTapGesture { item.readAt = .now; try? context.save() }
            }.onDelete { offsets in offsets.map { visible[$0] }.forEach(context.delete); try? context.save() }
        }.navigationTitle("Notifications").toolbar { if !visible.isEmpty { Button("Mark all read") { visible.forEach { $0.readAt = .now }; try? context.save() } } }
    }
}
