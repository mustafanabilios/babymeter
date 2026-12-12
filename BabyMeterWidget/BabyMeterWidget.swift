import WidgetKit
import SwiftUI
import UIKit

// MARK: - Timeline

struct BabyEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    let photoIndex: Int

    var age: BabyAge? {
        snapshot.map { BabyAge(birthDate: $0.birthDate, gestationalWeeks: $0.gestationalWeeks, now: date) }
    }

    var photo: UIImage? {
        guard let url = snapshot?.photoURL(at: photoIndex) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

struct BabyProvider: TimelineProvider {
    private func load() -> WidgetSnapshot? {
        let snapshot = WidgetSnapshot.load()
        if let language = snapshot?.language { L10n.code = language }
        return snapshot
    }

    func placeholder(in context: Context) -> BabyEntry {
        BabyEntry(date: .now, snapshot: .sample, photoIndex: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (BabyEntry) -> Void) {
        completion(BabyEntry(date: .now, snapshot: load() ?? .sample, photoIndex: 0))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BabyEntry>) -> Void) {
        let snapshot = load()
        let now = Date.now
        let calendar = Calendar.current
        let photos = max(1, snapshot?.photoFiles.count ?? 1)
        let dayIndex = calendar.ordinality(of: .day, in: .era, for: now) ?? 0

        var dates: [Date] = (0..<8).map { now.addingTimeInterval(Double($0) * 3 * 3600) }
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            dates.append(midnight)
        }
        dates.sort()
        let entries = dates.enumerated().map { i, date in
            BabyEntry(date: date, snapshot: snapshot, photoIndex: (dayIndex + i) % photos)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Widget

struct BabyPhotoWidget: Widget {
    let kind = "BabyMeterPhoto"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: BabyProvider()) { entry in
            BabyWidgetView(entry: entry)
                .widgetURL(URL(string: "babymeter://today"))
        }
        .configurationDisplayName(tr("Baby photo & age", "صورة الطفل وعمره"))
        .description(tr("Your baby's photo, age and what's new this week.", "صورة طفلك وعمره وما الجديد هذا الأسبوع."))
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

@main
struct BabyMeterWidgets: WidgetBundle {
    var body: some Widget {
        BabyPhotoWidget()
    }
}

// MARK: - Views

struct BabyWidgetView: View {
    let entry: BabyEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, let age = entry.age {
                switch family {
                case .systemSmall: SmallView(entry: entry, snapshot: snapshot, age: age)
                case .systemMedium: MediumView(entry: entry, snapshot: snapshot, age: age)
                case .systemLarge: LargeView(entry: entry, snapshot: snapshot, age: age)
                case .accessoryCircular: CircularView(age: age)
                case .accessoryRectangular: RectangularView(snapshot: snapshot, age: age)
                case .accessoryInline: Text("\(snapshot.babyName) · \(age.text)")
                default: SmallView(entry: entry, snapshot: snapshot, age: age)
                }
            } else {
                EmptyStateView()
            }
        }
        .environment(\.layoutDirection, L10n.isArabic ? .rightToLeft : .leftToRight)
    }
}

private struct PhotoBackground: View {
    let image: UIImage?
    let name: String

    var body: some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            ZStack {
                LinearGradient(colors: [Palette.claySoft, Palette.butterSoft], startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: 64, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.clay.opacity(0.5))
            }
        }
    }
}

private struct AgeLine: View {
    let age: BabyAge
    var size: CGFloat = 22

    var body: some View {
        let h = age.headline
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(h.value).font(.system(size: size, weight: .semibold, design: .serif))
            Text(h.unit).font(.system(size: size * 0.62, weight: .semibold))
        }
    }
}

private struct SmallView: View {
    let entry: BabyEntry
    let snapshot: WidgetSnapshot
    let age: BabyAge

    var body: some View {
        let image = entry.photo
        ZStack(alignment: .bottomLeading) {
            if image != nil {
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(snapshot.babyName)
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .lineLimit(1)
                AgeLine(age: age, size: 24)
                if let detail = age.headline.detail {
                    Text(detail).font(.caption2.weight(.medium)).opacity(0.85)
                }
            }
            .foregroundStyle(image != nil ? Color.white : Palette.ink)
            .padding(14)
        }
        .containerBackground(for: .widget) { PhotoBackground(image: image, name: snapshot.babyName) }
    }
}

private struct MediumView: View {
    let entry: BabyEntry
    let snapshot: WidgetSnapshot
    let age: BabyAge

    var body: some View {
        HStack(spacing: 14) {
            PhotoBackground(image: entry.photo, name: snapshot.babyName)
                .frame(width: 132, height: 132)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(snapshot.babyName)
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text(age.text)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Palette.clay)
                    .lineLimit(2)
                Spacer(minLength: 4)
                Text(tr("This week", "هذا الأسبوع").uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Palette.inkFaint)
                Text(snapshot.headline)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .containerBackground(for: .widget) { WidgetPaper() }
    }
}

private struct LargeView: View {
    let entry: BabyEntry
    let snapshot: WidgetSnapshot
    let age: BabyAge

    var body: some View {
        let next = age.nextMonthBirthday
        VStack(alignment: .leading, spacing: 10) {
            PhotoBackground(image: entry.photo, name: snapshot.babyName)
                .frame(maxWidth: .infinity)
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            HStack(alignment: .firstTextBaseline) {
                Text(snapshot.babyName)
                    .font(.system(size: 24, weight: .semibold, design: .serif))
                    .lineLimit(1)
                Spacer()
                Text(tr("Day \(age.days + 1)", "اليوم \(age.days + 1)"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.inkSoft)
            }
            .foregroundStyle(Palette.ink)
            Text(age.text)
                .font(.headline)
                .foregroundStyle(Palette.clay)
            Text(snapshot.headline)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .lineLimit(2)
            Spacer(minLength: 0)
            HStack {
                Label(tr("\(Count.months(next.months)) in \(Count.days(next.daysLeft))", "\(Count.months(next.months)) بعد \(Count.days(next.daysLeft))"), systemImage: "calendar")
                Spacer()
                if snapshot.firstsCount > 0 {
                    Label(tr("\(snapshot.firstsCount) firsts", "\(snapshot.firstsCount) من الأوائل"), systemImage: "sparkles")
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.inkSoft)
        }
        .padding(14)
        .containerBackground(for: .widget) { WidgetPaper() }
    }
}

private struct CircularView: View {
    let age: BabyAge

    var body: some View {
        let md = age.monthsAndDays
        let fraction = min(1, Double(md.days) / 30.0)
        Gauge(value: fraction) {
            Text("")
        } currentValueLabel: {
            VStack(spacing: -2) {
                Text(age.days < 91 ? "\(age.weeks)" : "\(md.months)")
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                Text(age.days < 91 ? tr("wk", "أسب") : tr("mo", "شهر"))
                    .font(.system(size: 9, weight: .semibold))
            }
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .containerBackground(for: .widget) { AccessoryWidgetBackground() }
    }
}

private struct RectangularView: View {
    let snapshot: WidgetSnapshot
    let age: BabyAge

    var body: some View {
        let next = age.nextMonthBirthday
        VStack(alignment: .leading, spacing: 1) {
            Text(snapshot.babyName).font(.headline).widgetAccentable()
            Text(age.text).font(.caption)
            Text(tr("\(Count.months(next.months)) in \(Count.days(next.daysLeft))", "\(Count.months(next.months)) بعد \(Count.days(next.daysLeft))"))
                .font(.caption2)
                .opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Color.clear }
    }
}

private struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "heart.fill").foregroundStyle(Palette.clay)
            Text(tr("Open BabyMeter to add your baby", "افتح بيبي ميتر لإضافة طفلك"))
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.ink)
        }
        .padding()
        .containerBackground(for: .widget) { WidgetPaper() }
    }
}
