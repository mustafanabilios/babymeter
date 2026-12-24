import SwiftUI
import UIKit

// The screen that opens from the iPhone's share sheet: the photos, moment or first, the day, a few words.

/// One photo or video being added.
struct SharedMedia: Identifiable {
    let id = UUID()
    let url: URL
    let isVideo: Bool
    var thumb: UIImage?
    var taken: Date?
    var seconds: Double = 0
}

@MainActor
@Observable
final class ShareDraft {
    var context: ShareContext?
    var media: [SharedMedia] = []
    /// Still being copied out of the other app.
    var arriving = 0
    /// More were shared than fit in one moment.
    var tooMany = false

    var babyID = ""
    var asFirst = false
    var firstID: String?
    var customTitle = ""
    var note = ""
    /// The one photo that goes with a first, or that the free plan keeps.
    var chosen: UUID?
    private(set) var date = Date.now
    private var dateChosen = false

    enum Block { case notReady, plusVideo, plusPhotos }

    init(context: ShareContext?) {
        self.context = context
        babyID = context?.current ?? ""
        if baby == nil { babyID = context?.babies.first?.id ?? "" }
    }

    var baby: ShareContext.BabyInfo? { context?.babies.first { $0.id == babyID } }
    var isPremium: Bool { context?.isPremium ?? false }

    /// Only one of the photos is kept: a first has one, and so does a moment on the free plan.
    var keepsOne: Bool { asFirst || !isPremium }

    func add(_ item: SharedMedia) {
        media.append(item)
        if !isPremium, item.isVideo == false, media.first(where: { $0.id == chosen })?.isVideo != false { chosen = item.id }
        if chosen == nil { chosen = item.id }
        // The day it happened, not the day it was shared.
        if !dateChosen, let day = media.compactMap(\.taken).min() { date = clamp(day) }
    }

    func pickDate(_ day: Date) { date = clamp(day); dateChosen = true }

    var dateRange: ClosedRange<Date> { min(baby?.birth ?? .distantPast, .now)...Date.now }

    private func clamp(_ day: Date) -> Date { min(max(day, dateRange.lowerBound), dateRange.upperBound) }

    /// Why this can't be saved from here, if it can't.
    var block: Block? {
        guard context != nil, baby != nil else { return .notReady }
        guard !isPremium, arriving == 0, !media.isEmpty else { return nil }
        if media.allSatisfy(\.isVideo) { return .plusVideo }
        if let left = baby?.photosLeft, left <= 0 { return .plusPhotos }
        return nil
    }

    /// Firsts still waiting for their photo, the most likely for the baby's age that day first.
    var firsts: [FirstKind] {
        guard let baby else { return [] }
        let months = date.timeIntervalSince(baby.birth) / 86_400 / 30.44
        let done = Set(baby.firstsWithPhoto)
        return FirstsCatalog.all.filter { !done.contains($0.id) }
            .sorted { abs($0.typicalMonths - months) < abs($1.typicalMonths - months) }
    }

    var canSave: Bool {
        guard block == nil, arriving == 0, !kept.isEmpty else { return false }
        guard asFirst else { return true }
        guard let firstID else { return false }
        return firstID != "custom" || !customTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// What will be saved, in order.
    var kept: [SharedMedia] {
        if keepsOne { return media.filter { $0.id == chosen && (isPremium || !$0.isVideo) } }
        return media
    }

    func save() throws {
        let keep = kept
        let files = keep.enumerated().map { i, m in
            SharedItem.File(name: "\(i).\(m.url.pathExtension.isEmpty ? (m.isVideo ? "mov" : "jpg") : m.url.pathExtension)", isVideo: m.isVideo)
        }
        let item = SharedItem(id: UUID(), baby: babyID, first: asFirst ? firstID : nil,
                              customTitle: asFirst && firstID == "custom" ? customTitle.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
                              note: note.trimmingCharacters(in: .whitespacesAndNewlines), date: date, createdAt: .now, files: files)
        try ShareBox.leave(item, files: keep.map(\.url))
    }
}

struct ShareSheetView: View {
    @State var draft: ShareDraft
    /// true when something was saved.
    let close: (Bool) -> Void

    @State private var saved = false
    @State private var failed = false
    @State private var showsAllFirsts = false
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground().ignoresSafeArea()
                if saved { done } else { form }
            }
            .navigationTitle(tr("Add to BabyMeter", "أضف إلى BabyMeter"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(tr("Add to BabyMeter", "أضف إلى BabyMeter")).font(.serif(.headline, weight: .bold)).foregroundStyle(Palette.ink)
                }
                if !saved {
                    ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { close(false) } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(tr("Save", "حفظ")) { save() }
                            .fontWeight(.semibold)
                            .disabled(!draft.canSave)
                            .accessibilityIdentifier("share.save")
                    }
                }
            }
        }
        .tint(Palette.clay)
        .environment(\.locale, L10n.locale)
        .environment(\.layoutDirection, L10n.isArabic ? .rightToLeft : .leftToRight)
        .alert(tr("It couldn't be saved", "تعذّر الحفظ"), isPresented: $failed) {
            Button(tr("OK", "حسنًا"), role: .cancel) {}
        } message: {
            Text(tr("Make sure your iPhone has some free space, then try again.", "تأكد من وجود مساحة فارغة على الآيفون ثم حاول مرة أخرى."))
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                pictures
                if let block = draft.block {
                    blocked(block)
                } else {
                    kindSwitch
                    if draft.asFirst { firstChoice }
                    if (draft.context?.babies.count ?? 0) > 1 { babies }
                    details
                }
            }
            .padding(20)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: draft.asFirst)
    }

    // MARK: Photos

    private var pictures: some View {
        VStack(alignment: .leading, spacing: 10) {
            if draft.media.count + draft.arriving <= 1 {
                tile(draft.media.first, width: nil, height: 270)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(draft.media) { m in
                            Button {
                                guard draft.keepsOne else { return }
                                UISelectionFeedbackGenerator().selectionChanged()
                                withAnimation(.snappy(duration: 0.25)) { draft.chosen = m.id }
                            } label: { tile(m, width: 150, height: 200) }
                                .buttonStyle(.plain)
                                // Not `disabled`: that would grey out photos that are all being kept.
                                .allowsHitTesting(draft.keepsOne && (!m.isVideo || draft.isPremium))
                                .accessibilityAddTraits(draft.keepsOne && draft.chosen == m.id ? .isSelected : [])
                        }
                        ForEach(0..<draft.arriving, id: \.self) { _ in tile(nil, width: 150, height: 200) }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.horizontal, -20)
            }
            if let line = pictureNote {
                Text(line).font(.footnote).foregroundStyle(Palette.inkSoft)
            }
        }
    }

    private var pictureNote: String? {
        guard draft.block == nil else { return nil }
        let several = draft.media.count > 1
        if draft.asFirst {
            if draft.kept.first?.isVideo == true {
                return tr("The Firsts Book keeps a picture from the video. The video itself goes to Moments.", "كتاب الأوائل يحفظ صورة من الفيديو، والفيديو نفسه يُضاف إلى اللحظات.")
            }
            return several ? tr("A first keeps one photo. Tap the one you want.", "لكل أول مرة صورة واحدة. اضغط على التي تريدها.") : nil
        }
        if !draft.isPremium, several {
            return tr("One photo per moment. Tap the one to keep. Plus keeps up to 10, with videos.", "صورة واحدة لكل لحظة. اضغط على التي تريد حفظها. مع بلس حتى 10 صور وفيديوهات.")
        }
        if draft.tooMany { return tr("A moment holds 10. The first 10 are here.", "اللحظة تتسع لـ10، وهذه أول 10.") }
        return nil
    }

    private func tile(_ m: SharedMedia?, width: CGFloat?, height: CGFloat) -> some View {
        let dimmed = m != nil && draft.keepsOne && draft.media.count > 1 && draft.chosen != m?.id
        return Color.clear
            .frame(maxWidth: width ?? .infinity)
            .frame(width: width, height: height)
            .overlay {
                if let image = m?.thumb {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Palette.sunken.overlay { if m == nil { ProgressView() } else { Image(systemName: "photo").foregroundStyle(Palette.inkFaint) } }
                }
            }
            .overlay(alignment: .bottomLeading) {
                if let m, m.isVideo {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                        Text(String(format: "%d:%02d", Int(m.seconds) / 60, Int(m.seconds) % 60))
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(10)
                }
            }
            .opacity(dimmed ? 0.4 : 1)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                if m != nil, draft.keepsOne, draft.media.count > 1, draft.chosen == m?.id {
                    RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Palette.clay, lineWidth: 3)
                }
            }
    }

    // MARK: Moment or first

    private var kindSwitch: some View {
        HStack(spacing: 10) {
            kindButton(tr("A moment", "لحظة"), tr("An everyday memory", "ذكرى من يومكم"), icon: .memories, on: !draft.asFirst) { draft.asFirst = false }
                .accessibilityIdentifier("share.moment")
            kindButton(tr("A first", "أول مرة"), tr("For the Firsts Book", "لكتاب الأوائل"), icon: .sparkle, on: draft.asFirst) { draft.asFirst = true }
                .accessibilityIdentifier("share.first")
        }
    }

    private func kindButton(_ title: String, _ line: String, icon: BMIcon, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            guard !on else { return }
            typing = false
            UISelectionFeedbackGenerator().selectionChanged()
            action()
        } label: {
            VStack(spacing: 6) {
                IconBlob(icon: icon, tint: on ? Palette.clay : Palette.inkFaint, size: 46)
                Text(title).font(.serif(.headline, weight: .bold)).foregroundStyle(on ? Palette.clay : Palette.ink)
                Text(line).font(.caption).foregroundStyle(Palette.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(on ? Palette.claySoft : Palette.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(on ? Palette.clay : Palette.hairline, lineWidth: on ? 2 : 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private var firstChoice: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Which first is it?", "أي أول مرة هي؟")).font(.serif(.title3)).foregroundStyle(Palette.ink)
            let all = draft.firsts
            let shown = showsAllFirsts ? all : Array(all.prefix(5))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                ForEach(shown) { kind in
                    firstButton(kind.title.text, icon: kind.icon, id: kind.id)
                }
                firstButton(tr("Something else", "شيء آخر"), icon: .sparkle, id: "custom")
            }
            if all.count > shown.count {
                Button(tr("Show all", "عرض الكل")) { withAnimation(.snappy) { showsAllFirsts = true } }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.clay)
            }
            if draft.firstID == "custom" {
                TextField(tr("What happened for the first time?", "ماذا حدث لأول مرة؟"), text: $draft.customTitle)
                    .focused($typing)
                    .padding(16)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .transition(.opacity)
    }

    private func firstButton(_ title: String, icon: BMIcon, id: String) -> some View {
        let on = draft.firstID == id
        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            draft.firstID = id
        } label: {
            VStack(spacing: 6) {
                BMIconView(icon: icon, size: 28, color: on ? Palette.clay : Palette.inkSoft)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(on ? Palette.clay : Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 82)
            .padding(.horizontal, 6)
            .background(on ? Palette.claySoft : Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(on ? Palette.clay : Palette.hairline, lineWidth: on ? 2 : 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("share.first.\(id)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Who, when, a few words

    private var babies: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(draft.context?.babies ?? []) { b in
                    let on = draft.babyID == b.id
                    Button { draft.babyID = b.id } label: {
                        Text(b.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(on ? Palette.onAccent : Palette.ink)
                            .padding(.horizontal, 18).padding(.vertical, 10)
                            .background(on ? Palette.clay : Palette.surface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            DatePicker(tr("Date", "التاريخ"), selection: Binding(get: { draft.date }, set: { draft.pickDate($0) }), in: draft.dateRange, displayedComponents: .date)
                .font(.headline)
                .foregroundStyle(Palette.ink)
            if let baby = draft.baby {
                Text(tr("\(baby.name) was \(BabyAge.text(birthDate: baby.birth, at: draft.date))", "كان عمر \(baby.name) \(BabyAge.text(birthDate: baby.birth, at: draft.date))"))
                    .font(.subheadline)
                    .foregroundStyle(Palette.clay)
                    .padding(.top, 4)
            }
            Divider().overlay(Palette.hairline).padding(.vertical, 14)
            TextField(draft.asFirst ? tr("How did it feel? Who was there?", "كيف كان الشعور؟ من كان حاضرًا؟") : tr("What happened?", "ماذا حدث؟"),
                      text: $draft.note, axis: .vertical)
                .lineLimit(3...8)
                .focused($typing)
        }
        .padding(18)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: Can't, and done

    private func blocked(_ block: ShareDraft.Block) -> some View {
        let (symbol, title, line): (String, String, String)
        switch block {
        case .notReady:
            (symbol, title, line) = ("heart", tr("Open BabyMeter first", "افتح BabyMeter أولًا"),
                tr("Add your baby in the app and open it once. After that, photos can be shared straight here.", "أضف طفلك في التطبيق وافتحه مرة واحدة، وبعدها يمكنك مشاركة الصور إلى هنا مباشرة."))
        case .plusVideo:
            (symbol, title, line) = ("video", tr("Videos are part of Plus", "الفيديوهات ضمن بلس"),
                tr("With BabyMeter Plus, moments keep videos and up to 10 photos. You can see it in the app, in Settings.", "مع بيبي ميتر بلس تحفظ اللحظات الفيديوهات وحتى 10 صور. تجده في إعدادات التطبيق."))
        case .plusPhotos:
            (symbol, title, line) = ("photo.stack", tr("Your free photos are full", "اكتملت صورك المجانية"),
                tr("BabyMeter Plus keeps as many as you like. You can see it in the app, in Settings.", "مع بيبي ميتر بلس تحفظ ما تشاء من الصور. تجده في إعدادات التطبيق."))
        }
        return VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 34)).foregroundStyle(Palette.clay)
            Text(title).font(.serif(.title2)).foregroundStyle(Palette.ink).multilineTextAlignment(.center)
            Text(line).font(.subheadline).foregroundStyle(Palette.inkSoft).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var done: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(Palette.sageSoft).frame(width: 112, height: 112)
                Image(systemName: "checkmark").font(.system(size: 44, weight: .bold)).foregroundStyle(Palette.sage)
            }
            Text(draft.asFirst ? tr("In the Firsts Book", "في كتاب الأوائل") : tr("In \(draft.baby?.name ?? "")'s memories", "في ذكريات \(draft.baby?.name ?? "")"))
                .font(.serif(.title2))
                .foregroundStyle(Palette.ink)
            Text(tr("It's waiting for you in BabyMeter.", "بانتظارك في BabyMeter.")).font(.subheadline).foregroundStyle(Palette.inkSoft)
        }
        .multilineTextAlignment(.center)
        .padding(30)
        .transition(.scale(scale: 0.92).combined(with: .opacity))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("share.done")
    }

    private func save() {
        typing = false
        do {
            try draft.save()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.36, dampingFraction: 0.8)) { saved = true }
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                close(true)
            }
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            failed = true
        }
    }
}
