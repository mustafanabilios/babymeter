import SwiftUI
import WidgetKit

private struct Snapshot: Codable {
    let babyName: String
    let dateOfBirth: Date
    let themeHex: [String]
    let activityTitle: String
    let activityID: String
    let upcomingMilestone: String?
    let storyCount: Int
    let showPhoto: Bool
    let showActivity: Bool
    let showMilestone: Bool
    let showCheckIn: Bool
    let hidePersonalDetails: Bool
    let generatedAt: Date
}

private struct Entry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot?
}

private struct Provider: TimelineProvider {
    private let suite = "group.com.superapp.babymeterbabygrowthandmilestonbf0d3"
    private let key = "active-baby-widget-v2.json"
    private let fileName = "active-baby-widget-v2.json"

    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, snapshot: sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? Entry(date: .now, snapshot: sample) : load())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let nextDay = Calendar.current.date(
            byAdding: .day,
            value: 1,
            to: Calendar.current.startOfDay(for: .now)
        ) ?? .now.addingTimeInterval(86_400)
        completion(Timeline(entries: [load()], policy: .after(nextDay)))
    }

    private func load() -> Entry {
        let fileData = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: suite
        ).flatMap { try? Data(contentsOf: $0.appendingPathComponent(fileName)) }
        let defaultsData = UserDefaults(suiteName: suite)?.data(forKey: key)
        let snapshot = [fileData, defaultsData]
            .compactMap { $0 }
            .lazy
            .compactMap { try? JSONDecoder().decode(Snapshot.self, from: $0) }
            .first
        return Entry(date: .now, snapshot: snapshot)
    }

    private var sample: Snapshot {
        Snapshot(
            babyName: "Little one",
            dateOfBirth: .now.addingTimeInterval(-15_552_000),
            themeHex: ["3F8F5C", "EEF6D2"],
            activityTitle: "Share a quiet moment together",
            activityID: "",
            upcomingMilestone: "Reaches for objects",
            storyCount: 6,
            showPhoto: true,
            showActivity: true,
            showMilestone: true,
            showCheckIn: true,
            hidePersonalDetails: false,
            generatedAt: .now
        )
    }
}

private extension Color {
    init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 255) / 255,
            green: Double((value >> 8) & 255) / 255,
            blue: Double(value & 255) / 255
        )
    }
}

private struct BabyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                content(snapshot)
            } else {
                emptyContent
            }
        }
        .widgetURL(URL(string: "babymeter://today"))
    }

    private func content(_ snapshot: Snapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header(snapshot)
            if family == .systemMedium {
                suggestion(snapshot)
            }
            Spacer(minLength: 2)
            footer(snapshot)
        }
        .containerBackground(background(snapshot), for: .widget)
    }

    private func header(_ snapshot: Snapshot) -> some View {
        HStack(spacing: 8) {
            if snapshot.showPhoto && !snapshot.hidePersonalDetails {
                Text(String(snapshot.babyName.prefix(1)).uppercased())
                    .font(.headline)
                    .frame(width: 30, height: 30)
                    .background(.white.opacity(0.72), in: Circle())
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(snapshot.hidePersonalDetails ? "Your baby" : snapshot.babyName)
                    .font(.headline)
                    .lineLimit(1)
                if !snapshot.hidePersonalDetails {
                    Text(age(snapshot.dateOfBirth))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func suggestion(_ snapshot: Snapshot) -> some View {
        if snapshot.showActivity {
            Label(snapshot.activityTitle, systemImage: "figure.2.and.child.holdinghands")
                .font(.subheadline)
                .lineLimit(2)
        } else if snapshot.showMilestone, let milestone = snapshot.upcomingMilestone {
            Label(milestone, systemImage: "leaf.fill")
                .font(.subheadline)
                .lineLimit(2)
        } else {
            Text("Small moments, growing into a story.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func footer(_ snapshot: Snapshot) -> some View {
        HStack {
            Label("\(snapshot.storyCount) moments", systemImage: "sparkles.rectangle.stack")
                .font(.caption2)
                .lineLimit(1)
            Spacer()
            if snapshot.showCheckIn {
                Image(systemName: "plus.circle.fill")
                    .accessibilityLabel("Add a moment")
            }
        }
    }

    private func background(_ snapshot: Snapshot) -> some ShapeStyle {
        let colors = snapshot.themeHex.map(Color.init(hex:))
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var emptyContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "heart.text.square.fill")
                .font(.title)
                .foregroundStyle(.green)
            Text("Open BabyMeter once")
                .font(.headline)
            Text("We’ll prepare today’s age, idea, and story for this widget.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .containerBackground(.background, for: .widget)
    }

    private func age(_ dateOfBirth: Date) -> String {
        let components = Calendar.current.dateComponents([.month, .day], from: dateOfBirth, to: .now)
        let months = max(0, components.month ?? 0)
        return months > 0 ? "\(months) months old" : "\(max(0, components.day ?? 0)) days old"
    }
}

@main
struct BabyMeterWidget: Widget {
    let kind = "BabyMeterWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            BabyWidgetView(entry: entry)
        }
        .configurationDisplayName("BabyMeter Today")
        .description("Your baby’s age, one gentle idea, and growing story.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
