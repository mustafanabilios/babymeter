import SwiftUI
import Charts

/// One-tap logging of feeds, diapers and sleep, with an instant "is today normal?" answer.
/// This is the daily reason to open BabyMeter in the first months.
struct DailyBasicsCard: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @State private var toast: (text: String, log: CareLog)?
    @State private var draws: [CareKind: Int] = [:]
    @State private var showHistory = false

    private var summary: DailySummary { DailySummary(logs: baby.logList, age: baby.age) }
    private var activeSleep: CareLog? {
        baby.logList.first { $0.kind == CareKind.sleep.rawValue && $0.end == nil }
    }

    var body: some View {
        let s = summary
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Today's basics", "أساسيات اليوم"))
                        .font(.serif(.title3))
                        .foregroundStyle(Palette.ink)
                    Text(tr("Last 24 hours", "آخر 24 ساعة"))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                }
                Spacer()
                Button { showHistory = true } label: {
                    Text(tr("History", "السجل"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.clay)
                }
            }

            HStack(spacing: 10) {
                logButton(.feed, count: s.feeds)
                logButton(.wet, count: s.wet)
                logButton(.dirty, count: s.dirty)
                sleepButton(hours: s.sleepHours)
            }

            VStack(spacing: 10) {
                meter(tr("Wet diapers", "حفاضات مبللة"), count: s.wet, range: s.wetRange, status: s.status(s.wet, s.wetRange))
                meter(tr("Feeds", "رضعات"), count: s.feeds, range: s.feedRange, status: s.status(s.feeds, s.feedRange))
                if s.dirtyRange.min != nil {
                    meter(tr("Dirty diapers", "حفاضات براز"), count: s.dirty, range: s.dirtyRange, status: s.status(s.dirty, s.dirtyRange))
                }
                sleepMeter(s)
            }

            let verdict = s.verdict
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: verdict.isConcern ? "exclamationmark.circle.fill" : "checkmark.seal.fill")
                    .foregroundStyle(verdict.isConcern ? Palette.butter : Palette.sage)
                    .symbolEffect(.bounce, value: s.wet + s.feeds + s.dirty)
                Text(verdict.text)
                    .font(.subheadline)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((verdict.isConcern ? Palette.butterSoft : Palette.sageSoft).opacity(0.8),
                        in: RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous))
            .animation(Motion.fluid, value: verdict.text)

            if let toast {
                HStack {
                    Text(toast.text).font(.footnote.weight(.semibold)).foregroundStyle(Palette.onAccent)
                    Spacer()
                    Button(tr("Undo", "تراجع")) { undo(toast.log) }
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Palette.onAccent)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Palette.ink.opacity(0.85), in: Capsule())
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .card(padding: 20)
        .sheet(isPresented: $showHistory) { CareHistoryView(baby: baby) }
    }

    // MARK: Buttons

    private func logButton(_ kind: CareKind, count: Int) -> some View {
        Button { log(kind) } label: {
            VStack(spacing: 6) {
                IconBlob(icon: kind.icon, tint: tint(kind), size: 50, drawTrigger: draws[kind, default: 0])
                Text(kind.title).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                RollingNumber(value: count, font: .footnote.weight(.bold), color: Palette.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .contextMenu {
            if kind == .feed {
                Button(tr("Breast · left", "رضاعة · يسار")) { log(.feed, detail: "left") }
                Button(tr("Breast · right", "رضاعة · يمين")) { log(.feed, detail: "right") }
                Button(tr("Bottle", "رضّاعة")) { log(.feed, detail: "bottle") }
            }
            if kind == .wet || kind == .dirty {
                Button(tr("Wet + dirty", "مبلل + براز")) { log(.wet); log(.dirty) }
            }
        }
        .accessibilityLabel(tr("Log \(kind.title)", "سجّل \(kind.title)"))
    }

    private func sleepButton(hours: Double) -> some View {
        let sleeping = activeSleep != nil
        return Button { toggleSleep() } label: {
            VStack(spacing: 6) {
                ZStack {
                    if sleeping {
                        Circle().fill(Palette.sky.opacity(0.18)).frame(width: 50, height: 50).breathingGlow(Palette.sky)
                    }
                    IconBlob(icon: .sleep, tint: Palette.sky, size: 50, drawTrigger: draws[.sleep, default: 0])
                }
                Text(sleeping ? tr("Wake", "استيقظ") : CareKind.sleep.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                if let active = activeSleep, let start = active.start {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text(duration(context.date.timeIntervalSince(start)))
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Palette.sky)
                            .monospacedDigit()
                    }
                } else {
                    Text(String(format: "%.1f%@", hours, tr("h", "س")))
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Palette.inkSoft)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(sleeping ? tr("Baby woke up", "استيقظ الطفل") : tr("Start sleep", "بدء النوم"))
    }

    private func tint(_ kind: CareKind) -> Color {
        switch kind {
        case .feed: Palette.clay
        case .wet: Palette.sky
        case .dirty: Palette.butter
        case .sleep: Palette.sky
        }
    }

    // MARK: Meters

    private func meter(_ title: String, count: Int, range: DailyRange, status: DailySummary.Status) -> some View {
        let target = Double(range.min ?? max(count, 1))
        let fraction = min(1, Double(count) / max(target, 1))
        let color: Color = status == .low ? Palette.butter : (status == .onTrack ? Palette.sage : Palette.sky)
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink)
                Spacer()
                Text(tr("\(count) · usual \(range.text)", "\(count) · المعتاد \(range.text)"))
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
                    .contentTransition(.numericText())
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.sunken)
                    Capsule().fill(color).frame(width: max(6, proxy.size.width * fraction))
                }
            }
            .frame(height: 6)
            .animation(Motion.fluid, value: fraction)
        }
    }

    private func sleepMeter(_ s: DailySummary) -> some View {
        let range = s.sleepRange
        let fraction = min(1, s.sleepHours / range.high)
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(tr("Sleep", "النوم")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink)
                Spacer()
                Text(tr(String(format: "%.1f h · usual %.0f–%.0f h", s.sleepHours, range.low, range.high),
                        String(format: "%.1f س · المعتاد %.0f–%.0f س", s.sleepHours, range.low, range.high)))
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.sunken)
                    Capsule().fill(Palette.sky).frame(width: max(6, proxy.size.width * fraction))
                }
            }
            .frame(height: 6)
            .animation(Motion.fluid, value: fraction)
        }
    }

    // MARK: Actions

    private func log(_ kind: CareKind, detail: String? = nil) {
        let p = Persistence.shared
        let entry = p.make(CareLog.self, for: baby)
        entry.uuid = UUID()
        entry.kind = kind.rawValue
        entry.start = .now
        entry.end = kind == .sleep ? nil : .now
        entry.detail = detail
        entry.createdBy = state.displayAuthor
        entry.baby = baby
        p.save()
        baby.objectWillChange.send()
        Haptics.tap(.medium)
        draws[kind, default: 0] += 1
        showToast(kind.logged, entry)
    }

    private func toggleSleep() {
        if let active = activeSleep {
            active.end = .now
            Persistence.shared.save()
            baby.objectWillChange.send()
            Haptics.tap(.soft)
            draws[.sleep, default: 0] += 1
            let minutes = Int(((active.end ?? .now).timeIntervalSince(active.start ?? .now)) / 60)
            showToast(tr("Slept \(duration(Double(minutes) * 60))", "نام \(duration(Double(minutes) * 60))"), active)
        } else {
            log(.sleep)
        }
    }

    private func undo(_ log: CareLog) {
        if log.kind == CareKind.sleep.rawValue, log.end != nil, toast?.text.hasPrefix(tr("Slept", "نام")) == true {
            log.end = nil
            Persistence.shared.save()
        } else {
            Persistence.shared.delete(log)
        }
        baby.objectWillChange.send()
        withAnimation(Motion.fluid) { toast = nil }
    }

    private func showToast(_ text: String, _ log: CareLog) {
        withAnimation(Motion.bouncy) { toast = (text, log) }
        let id = log.objectID
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            if toast?.log.objectID == id { withAnimation(Motion.fluid) { toast = nil } }
        }
    }

    private func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds / 60))
        let h = total / 60, m = total % 60
        return h > 0 ? tr("\(h)h \(m)m", "\(h)س \(m)د") : tr("\(m)m", "\(m)د")
    }
}

// MARK: - History

struct CareHistoryView: View {
    @ObservedObject var baby: Baby
    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private struct DayCount: Identifiable {
        let id = UUID()
        let day: Date
        let kind: String
        let count: Int
    }

    private var week: [DayCount] {
        let cal = Calendar.current
        var result: [DayCount] = []
        for offset in (0..<7).reversed() {
            guard let day = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: .now)),
                  let next = cal.date(byAdding: .day, value: 1, to: day) else { continue }
            let logs = baby.logList.filter { ($0.start ?? .distantPast) >= day && ($0.start ?? .distantPast) < next }
            for kind in [CareKind.feed, .wet, .dirty] {
                result.append(DayCount(day: day, kind: kind.title, count: logs.filter { $0.kind == kind.rawValue }.count))
            }
        }
        return result
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Chart(week) { item in
                        BarMark(x: .value("Day", item.day, unit: .day), y: .value("Count", item.count))
                            .foregroundStyle(by: .value("Kind", item.kind))
                            .position(by: .value("Kind", item.kind))
                            .cornerRadius(4)
                    }
                    .chartForegroundStyleScale([CareKind.feed.title: Palette.clay, CareKind.wet.title: Palette.sky, CareKind.dirty.title: Palette.butter])
                    .frame(height: 180)
                    .blur(radius: store.isPremium ? 0 : 5)
                    .overlay {
                        if !store.isPremium {
                            Button(tr("See your week with Plus", "شاهد أسبوعك مع بلس")) { state.paywallReason = .growth }
                                .buttonStyle(PrimaryButtonStyle())
                                .frame(maxWidth: 260)
                        }
                    }
                } header: {
                    Text(tr("Last 7 days", "آخر 7 أيام"))
                }

                Section(tr("Recent", "الأحدث")) {
                    let recent = baby.logList.filter { ($0.start ?? .distantPast) > Date.now.addingTimeInterval(-48 * 3600) }
                    if recent.isEmpty {
                        Text(tr("Nothing logged in the last two days.", "لا تسجيلات في آخر يومين.")).foregroundStyle(Palette.inkSoft)
                    }
                    ForEach(recent, id: \.objectID) { log in
                        HStack(spacing: 12) {
                            let kind = CareKind(rawValue: log.kind ?? "") ?? .feed
                            BMIconView(icon: kind.icon, size: 22, color: Palette.clay)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(kind.title).font(.subheadline.weight(.semibold))
                                if let by = log.createdBy, !by.isEmpty {
                                    Text(by).font(.caption).foregroundStyle(Palette.inkSoft)
                                }
                            }
                            Spacer()
                            Text((log.start ?? .now).formatted(date: .omitted, time: .shortened))
                                .font(.footnote)
                                .foregroundStyle(Palette.inkSoft)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                Persistence.shared.delete(log)
                                baby.objectWillChange.send()
                            } label: { Label(tr("Delete", "حذف"), systemImage: "trash") }
                        }
                    }
                }
            }
            .navigationTitle(tr("Daily log", "السجل اليومي"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(tr("Done", "تم")) { dismiss() } }
            }
        }
        .paywallHost()
    }
}
