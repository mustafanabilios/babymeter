import AVFoundation
import AVKit
import CoreData
import SwiftUI

// Moments as stories. Each moment is a page; pages turn with an inner-cube motion: the page
// shrinks into a rounded card and swings on its outer edge while the soft backdrop shows
// between them. A row of round thumbnails sits in the milky fade at the bottom. The centre
// one grows and wears a ring; tapping it opens every photo and video in that moment.
//
//  • one photo   → a slow Ken Burns drift and a soft light sweep, so it feels featured
//  • many photos → they cross-fade in turn, with progress segments at the top
//  • a video     → it plays (muted on the Memories page, with sound in full screen)
//  • words only  → a calm typographic page

// MARK: - Inline stage on the Memories page

struct MomentStage: View {
    @ObservedObject var baby: Baby
    @Binding var selection: NSManagedObjectID?
    let paused: Bool
    let zoom: Namespace.ID
    let openStory: () -> Void
    let openAlbum: (Moment) -> Void

    @State private var visible = true

    var body: some View {
        MomentStoryPager(baby: baby, mode: .inline, selection: $selection, paused: paused || !visible,
                         zoom: zoom, onTapInline: openStory, onOpenAlbum: openAlbum)
            .background(StoryBackdrop(animated: false))
            .clipShape(RoundedRectangle(cornerRadius: MomentStoryPager.inlineRadius, style: .continuous))
            .aspectRatio(1 / 1.42, contentMode: .fit)
            .matchedTransitionSource(id: "moments-stage", in: zoom) { source in
                source.clipShape(RoundedRectangle(cornerRadius: MomentStoryPager.inlineRadius, style: .continuous))
            }
            .shadow(color: .black.opacity(0.08), radius: 22, y: 12)
            .onScrollVisibilityChange(threshold: 0.3) { visible = $0 }
    }
}

/// The soft pastel field the pages turn over.
struct StoryBackdrop: View {
    var animated = true

    var body: some View {
        if animated {
            BreathingBackground()
        } else {
            LinearGradient(colors: [Palette.claySoft, Palette.skySoft, Palette.butterSoft],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

// MARK: - Pager

struct MomentStoryPager: View {
    enum Mode { case inline, fullScreen }

    static let inlineRadius: CGFloat = 30
    static let bubbleSize: CGFloat = 52

    @ObservedObject var baby: Baby
    let mode: Mode
    @Binding var selection: NSManagedObjectID?
    var paused = false
    var muted = true
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0
    let zoom: Namespace.ID
    var onTapInline: () -> Void = {}
    let onOpenAlbum: (Moment) -> Void

    @State private var pagerID: NSManagedObjectID?
    @State private var bubbleID: NSManagedObjectID?
    @State private var width: CGFloat = 360

    private var radius: CGFloat { mode == .inline ? Self.inlineRadius : 46 }

    var body: some View {
        let moments = baby.momentList
        let current = selection ?? moments.first?.objectID
        ZStack(alignment: .bottom) {
            pages(moments, current: current)
            footer(moments, current: current)
                .padding(.bottom, bottomInset + (mode == .inline ? 12 : 16))
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onAppear {
            let start = selection.flatMap { id in moments.contains { $0.objectID == id } ? id : nil } ?? moments.first?.objectID
            selection = start
            pagerID = start
            bubbleID = start
        }
        .onChange(of: selection) { _, new in
            if pagerID != new { withAnimation(.smooth(duration: 0.6)) { pagerID = new } }
            if bubbleID != new { withAnimation(Motion.snappy) { bubbleID = new } }
        }
        .onChange(of: moments.count) { _, _ in
            let list = baby.momentList
            if let sel = selection, list.contains(where: { $0.objectID == sel }) { return }
            selection = list.first?.objectID
        }
    }

    // MARK: Pages

    private func pages(_ moments: [Moment], current: NSManagedObjectID?) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Array(moments.enumerated()), id: \.element.objectID) { index, moment in
                    MomentPage(moment: moment, birth: baby.birth, index: index, mode: mode,
                               active: moment.objectID == current && !paused,
                               muted: muted || mode == .inline, topInset: topInset,
                               onFinished: { step(from: moment, by: 1) },
                               onStepBack: { step(from: moment, by: -1) },
                               onTap: onTapInline)
                        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                        .containerRelativeFrame([.horizontal, .vertical])
                        .visualEffect { content, proxy in
                            // p: 0 when settled, toward -1 leaving to the left, toward 1 arriving from the right.
                            let w = max(proxy.size.width, 1)
                            let p = min(max(proxy.frame(in: .scrollView(axis: .horizontal)).minX / w, -1), 1)
                            return content
                                .scaleEffect(1 - abs(p) * 0.14)
                                .rotation3DEffect(.degrees(Double(-p) * 38), axis: (x: 0, y: 1, z: 0),
                                                  anchor: p > 0 ? .trailing : .leading, perspective: 0.55)
                                .brightness(-Double(abs(p)) * 0.06)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $pagerID)
        .onScrollPhaseChange { _, phase in
            if phase == .idle, let id = pagerID, id != selection {
                selection = id
                Haptics.select()
            }
        }
    }

    private func step(from moment: Moment, by delta: Int) {
        let list = baby.momentList
        guard let i = list.firstIndex(where: { $0.objectID == moment.objectID }), list.indices.contains(i + delta) else { return }
        let target = list[i + delta].objectID
        withAnimation(.smooth(duration: 0.6)) { pagerID = target }
        selection = target
    }

    // MARK: Footer: bubbles and caption

    private func footer(_ moments: [Moment], current: NSManagedObjectID?) -> some View {
        let moment = moments.first { $0.objectID == current }
        return VStack(spacing: 2) {
            bubbles(moments)
            if let moment {
                caption(moment)
                    .id(moment.objectID)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .animation(Motion.gentle, value: current)
    }

    /// How far a bubble sits from the centre of the strip, 0 (centred) to 1 (a bubble or more away).
    nonisolated private static func distance(_ proxy: GeometryProxy, size: CGFloat) -> CGFloat {
        let frame: CGRect = proxy.frame(in: .scrollView(axis: .horizontal))
        let viewport: CGFloat = proxy.bounds(of: .scrollView(axis: .horizontal))?.width ?? 0
        let offset: CGFloat = abs(frame.midX - viewport / 2)
        return min(offset / (size * 1.7), 1)
    }

    private func bubbles(_ moments: [Moment]) -> some View {
        let size = Self.bubbleSize
        return ScrollView(.horizontal) {
            LazyHStack(spacing: 14) {
                ForEach(Array(moments.enumerated()), id: \.element.objectID) { index, moment in
                    MomentBubble(moment: moment, index: index, selected: moment.objectID == selection, size: size)
                        .matchedTransitionSource(id: moment.objectID, in: zoom)
                        .visualEffect { content, proxy in
                            let d = Self.distance(proxy, size: size)
                            return content.scaleEffect(1.26 - 0.42 * d).opacity(1.0 - 0.45 * Double(d))
                        }
                        .onTapGesture {
                            if moment.objectID == selection {
                                if moment.mediaCount > 0 {
                                    Haptics.tap()
                                    onOpenAlbum(moment)
                                } else if mode == .inline {
                                    onTapInline()
                                }
                            } else {
                                Haptics.select()
                                selection = moment.objectID
                            }
                        }
                        .accessibilityLabel(BabyAge.text(birthDate: baby.birth, at: moment.date ?? .now))
                        .accessibilityAddTraits(.isButton)
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, max(0, (width - size) / 2), for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $bubbleID, anchor: .center)
        .onScrollPhaseChange { _, phase in
            if phase == .idle, let id = bubbleID, id != selection {
                selection = id
                Haptics.select()
            }
        }
        .frame(height: size * 1.3 + 24)
    }

    private func caption(_ moment: Moment) -> some View {
        let age = BabyAge.text(birthDate: baby.birth, at: moment.date ?? .now)
        var meta: [String] = []
        if let date = moment.date { meta.append(date.longText) }
        if let by = moment.createdBy, !by.isEmpty { meta.append(tr("Saved by \(by)", "حفظها \(by)")) }
        let note = moment.mediaCount > 0 ? (moment.note ?? "") : ""
        return VStack(spacing: 3) {
            HStack(spacing: 5) {
                Text(age)
                if moment.isFavorite { Image(systemName: "heart.fill").font(.caption2) }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.clay)
            if !note.isEmpty {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(Palette.ink)
                    .lineLimit(2)
            }
            Text(meta.joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(Palette.inkSoft)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 26)
        .allowsHitTesting(false)
    }
}

// MARK: - Bubble

struct MomentBubble: View {
    @ObservedObject var moment: Moment
    let index: Int
    let selected: Bool
    let size: CGFloat

    private var ring: AngularGradient {
        AngularGradient(colors: [Palette.clay, Palette.butter, Palette.claySoft, Palette.clay], center: .center)
    }

    var body: some View {
        ZStack {
            if let image = ImageTools.thumbnail(for: moment.photo, key: moment.cacheKey, maxSide: 220) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ReelTint.soft(index)
                BMIconView(icon: .sparkle, size: size * 0.46, color: ReelTint.strong(index), weight: 1.4)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .padding(3.5)
        .background {
            Circle().strokeBorder(selected ? AnyShapeStyle(ring) : AnyShapeStyle(Color.white.opacity(0.9)),
                                  lineWidth: selected ? 2.5 : 1.5)
        }
        .overlay(alignment: .topTrailing) { badge }
        .contentShape(Circle())
        .animation(Motion.snappy, value: selected)
    }

    @ViewBuilder
    private var badge: some View {
        if moment.hasVideo {
            Image(systemName: "play.fill")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 17, height: 17)
                .background(Palette.clay, in: Circle())
                .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
        } else if moment.mediaCount > 1 {
            Text("\(moment.mediaCount)")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Palette.onAccent)
                .frame(minWidth: 17, minHeight: 17)
                .background(Palette.clay, in: Circle())
                .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
        }
    }
}

// MARK: - Page

struct MomentPage: View {
    @ObservedObject var moment: Moment
    let birth: Date
    let index: Int
    let mode: MomentStoryPager.Mode
    let active: Bool
    let muted: Bool
    let topInset: CGFloat
    let onFinished: () -> Void
    let onStepBack: () -> Void
    let onTap: () -> Void

    @Environment(\.layoutDirection) private var direction
    @State private var itemIndex = 0
    @State private var segmentStart = Date()
    @State private var elapsedBefore: TimeInterval = 0
    @State private var restart = 0
    @State private var holding = false
    @GestureState private var pressing = false

    private var running: Bool { active && !holding }
    private var clockKey: String { "\(active)-\(holding)-\(itemIndex)-\(restart)" }

    var body: some View {
        let items = moment.storyItems
        let count = max(items.count, 1)
        let current = items.isEmpty ? nil : items[min(itemIndex, items.count - 1)]
        GeometryReader { geo in
            ZStack {
                if let current {
                    StoryMediaView(item: current, playing: running, muted: muted,
                                   featured: items.count == 1, restart: restart, seed: index)
                        .id(current.id)
                        .transition(.opacity)
                    shades
                } else {
                    TextMomentPage(moment: moment, index: index, active: active)
                }
                if mode == .fullScreen || count > 1 {
                    VStack {
                        segments(count: count, item: current, onLight: current == nil)
                            .padding(.top, topInset + 10)
                            .padding(.horizontal, 12)
                        Spacer()
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture { location in tap(at: location, width: geo.size.width, count: count) }
            .simultaneousGesture(LongPressGesture(minimumDuration: .infinity).updating($pressing) { value, state, _ in state = value },
                                 including: mode == .fullScreen ? .all : .subviews)
        }
        .task(id: clockKey) { await runClock(items: items) }
        .onChange(of: active) { _, isActive in
            elapsedBefore = 0
            if isActive { restart += 1 }
        }
        .onChange(of: pressing) { _, isPressing in setHolding(isPressing) }
    }

    private var shades: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0.32), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: topInset + 120)
            Spacer()
            LinearGradient(stops: [.init(color: Palette.linen.opacity(0), location: 0),
                                   .init(color: Palette.linen.opacity(0.72), location: 0.45),
                                   .init(color: Palette.linen.opacity(0.97), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 260)
        }
        .allowsHitTesting(false)
    }

    private func segments(count: Int, item: StoryItem?, onLight: Bool) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running)) { context in
            let elapsed = running ? elapsedBefore + context.date.timeIntervalSince(segmentStart) : elapsedBefore
            let fill = min(max(elapsed / duration(of: item), 0), 1)
            HStack(spacing: 4) {
                ForEach(0..<count, id: \.self) { i in
                    Capsule()
                        .fill((onLight ? Palette.ink : Color.white).opacity(0.3))
                        .overlay {
                            Capsule()
                                .fill(onLight ? Palette.ink : Color.white)
                                .scaleEffect(x: i < itemIndex ? 1 : (i == itemIndex ? fill : 0), y: 1, anchor: .leading)
                        }
                }
            }
            .frame(height: 2.5)
        }
        .allowsHitTesting(false)
    }

    // MARK: Clock

    private func duration(of item: StoryItem?) -> TimeInterval {
        guard let item else { return 6 }
        switch item.kind {
        case .video: return max(item.duration, 1)
        case .photo: return mode == .inline ? 4.5 : 5
        }
    }

    private func runClock(items: [StoryItem]) async {
        guard running else { return }
        let item = items.isEmpty ? nil : items[min(itemIndex, items.count - 1)]
        // On the Memories page a single photo or a page of words simply rests.
        if mode == .inline && items.count <= 1 && item?.kind != .video { return }
        segmentStart = .now
        let remaining = max(0.05, duration(of: item) - elapsedBefore)
        try? await Task.sleep(for: .seconds(remaining))
        guard !Task.isCancelled else { return }
        advance(count: max(items.count, 1))
    }

    private func advance(count: Int) {
        elapsedBefore = 0
        if itemIndex < count - 1 {
            withAnimation(.easeInOut(duration: 0.55)) { itemIndex += 1 }
            restart += 1
        } else if mode == .fullScreen {
            onFinished()
        } else {
            withAnimation(.easeInOut(duration: 0.55)) { itemIndex = 0 }
            restart += 1
        }
    }

    private func setHolding(_ value: Bool) {
        guard active, value != holding else { return }
        if value { elapsedBefore += Date().timeIntervalSince(segmentStart) }
        holding = value
    }

    private func tap(at point: CGPoint, width: CGFloat, count: Int) {
        guard mode == .fullScreen else { onTap(); return }
        Haptics.tap(.soft)
        let backZone = direction == .leftToRight ? point.x < width * 0.3 : point.x > width * 0.7
        if backZone {
            if itemIndex > 0 {
                elapsedBefore = 0
                withAnimation(.easeInOut(duration: 0.35)) { itemIndex -= 1 }
                restart += 1
            } else {
                onStepBack()
            }
        } else {
            advance(count: count)
        }
    }
}

// MARK: - Media

struct StoryMediaView: View {
    let item: StoryItem
    let playing: Bool
    let muted: Bool
    let featured: Bool
    let restart: Int
    let seed: Int

    @State private var url: URL?

    var body: some View {
        ZStack {
            KenBurnsImage(image: item.image(maxSide: 1600), active: playing && item.kind == .photo,
                          featured: featured && item.kind == .photo, seed: seed)
            if item.kind == .video, let url {
                StoryVideoPlayer(url: url, playing: playing, muted: muted, restart: restart)
                    .transition(.opacity)
            }
        }
        .task(id: "\(item.id)-\(playing)") {
            guard item.kind == .video, playing, url == nil, let media = item.media else { return }
            let ready = await VideoCache.url(for: media)
            withAnimation(.easeOut(duration: 0.25)) { url = ready }
        }
    }
}

/// A photo that slowly drifts while it's on screen. A lone photo also gets a light sweep.
struct KenBurnsImage: View {
    let image: UIImage?
    let active: Bool
    let featured: Bool
    let seed: Int

    @State private var zoomed = false
    @State private var sweep = 0

    private static let anchors: [UnitPoint] = [.topLeading, .bottomTrailing, .topTrailing, .bottomLeading, .center]

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(zoomed ? (featured ? 1.14 : 1.08) : 1, anchor: Self.anchors[abs(seed) % Self.anchors.count])
                } else {
                    Palette.sunken
                }
            }
            .clipped()
            .overlay { if featured { LightSweep(trigger: sweep) } }
            .onChange(of: active, initial: true) { _, on in
                if on {
                    withAnimation(.easeInOut(duration: featured ? 10 : 6).repeatForever(autoreverses: true)) { zoomed = true }
                    if featured { sweep += 1 }
                } else {
                    withAnimation(.easeOut(duration: 0.5)) { zoomed = false }
                }
            }
    }
}

/// A soft diagonal band of light that crosses the photo once.
struct LightSweep: View {
    let trigger: Int

    var body: some View {
        GeometryReader { geo in
            LinearGradient(colors: [.white.opacity(0), .white.opacity(0.42), .white.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: geo.size.width * 0.42, height: geo.size.height * 1.6)
                .rotationEffect(.degrees(16))
                .keyframeAnimator(initialValue: CGFloat(-1.2), trigger: trigger) { content, x in
                    content.offset(x: x * geo.size.width)
                } keyframes: { _ in
                    KeyframeTrack {
                        LinearKeyframe(-1.2, duration: 0.45)
                        CubicKeyframe(1.4, duration: 1.7)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .blendMode(.plusLighter)
        }
        .clipped()
        .allowsHitTesting(false)
    }
}

/// A moment saved with words only.
struct TextMomentPage: View {
    @ObservedObject var moment: Moment
    let index: Int
    let active: Bool

    @State private var draw = 0

    var body: some View {
        ZStack {
            LinearGradient(colors: [ReelTint.soft(index), Palette.linen], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 22) {
                BMIconView(icon: .sparkle, size: 46, color: ReelTint.strong(index), weight: 1.3, drawTrigger: draw)
                Text(moment.note ?? "")
                    .font(.serifSize(30, weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(7)
                    .minimumScaleFactor(0.55)
            }
            .padding(.horizontal, 34)
            .offset(y: -70)
        }
        .onChange(of: active, initial: true) { _, isActive in if isActive { draw += 1 } }
    }
}

// MARK: - Full screen

struct MomentStoryScreen: View {
    @ObservedObject var baby: Baby
    @Binding var selection: NSManagedObjectID?

    @Environment(\.dismiss) private var dismiss
    @State private var muted = false
    @State private var editing: ObjectSheet<Moment>?
    @State private var album: ObjectSheet<Moment>?
    @State private var confirmDelete = false
    @Namespace private var albumZoom

    private var current: Moment? {
        let list = baby.momentList
        return list.first { $0.objectID == selection } ?? list.first
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                StoryBackdrop().ignoresSafeArea()
                MomentStoryPager(baby: baby, mode: .fullScreen, selection: $selection,
                                 paused: editing != nil || album != nil || confirmDelete,
                                 muted: muted, topInset: geo.safeAreaInsets.top, bottomInset: geo.safeAreaInsets.bottom,
                                 zoom: albumZoom, onOpenAlbum: { album = ObjectSheet($0) })
                    .ignoresSafeArea()
                topBar.padding(.top, 22)
            }
        }
        .statusBarHidden()
        .sheet(item: $editing) { item in MomentEditor(baby: baby, existing: item.object) }
        .sheet(item: $album) { item in
            MomentAlbumView(moment: item.object, birth: baby.birth)
                .navigationTransition(.zoom(sourceID: item.object.objectID, in: albumZoom))
        }
        .confirmationDialog(tr("Delete this moment?", "حذف هذه اللحظة؟"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(tr("Delete moment", "حذف اللحظة"), role: .destructive) {
                if let current {
                    Persistence.shared.delete(current)
                    baby.objectWillChange.send()
                }
            }
        }
        .onAppear { try? AVAudioSession.sharedInstance().setCategory(.ambient) }
        .onChange(of: baby.momentList.count) { _, count in if count == 0 { dismiss() } }
    }

    private var topBar: some View {
        let onPhoto = (current?.mediaCount ?? 0) > 0
        return HStack(spacing: 10) {
            GlassCircleButton(systemImage: "xmark", onPhoto: onPhoto, label: tr("Close", "إغلاق")) { dismiss() }
            Spacer()
            if current?.hasVideo == true {
                GlassCircleButton(systemImage: muted ? "speaker.slash.fill" : "speaker.wave.2.fill", onPhoto: onPhoto,
                                  label: muted ? tr("Sound on", "تشغيل الصوت") : tr("Mute", "كتم الصوت")) { muted.toggle() }
            }
            Menu {
                if let current {
                    Button { editing = ObjectSheet(current) } label: { Label(tr("Edit", "تعديل"), systemImage: "pencil") }
                    Button {
                        current.isFavorite.toggle()
                        Persistence.shared.save()
                        baby.objectWillChange.send()
                        Haptics.success()
                    } label: {
                        Label(current.isFavorite ? tr("Remove from favourites", "إزالة من المفضّلة") : tr("Favourite", "مفضّلة"),
                              systemImage: current.isFavorite ? "heart.slash" : "heart")
                    }
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label(tr("Delete", "حذف"), systemImage: "trash")
                    }
                }
            } label: {
                StoryGlassIcon(systemImage: "ellipsis", onPhoto: onPhoto)
            }
            .accessibilityLabel(tr("More", "المزيد"))
        }
        .padding(.horizontal, 16)
        .animation(Motion.gentle, value: onPhoto)
    }
}

/// The look of GlassCircleButton, for places that need a label rather than a button.
struct StoryGlassIcon: View {
    let systemImage: String
    let onPhoto: Bool

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(onPhoto ? Color.white : Palette.ink)
            .frame(width: 44, height: 44)
            .background {
                if #available(iOS 26.0, *) {
                    Circle().fill(.clear).glassEffect(.regular, in: Circle())
                } else {
                    Circle().fill(onPhoto ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Palette.surface.opacity(0.85)))
                }
            }
            .contentShape(Circle())
    }
}

// MARK: - Album: every photo and video in a moment

struct MomentAlbumView: View {
    @ObservedObject var moment: Moment
    let birth: Date

    @Environment(\.dismiss) private var dismiss
    @Namespace private var zoom

    var body: some View {
        let items = moment.storyItems
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(BabyAge.text(birthDate: birth, at: moment.date ?? .now))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.clay)
                        if let note = moment.note, !note.isEmpty {
                            Text(note).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink)
                        }
                        Text(Count.make(items.count, "photo or video", "photos and videos",
                                        "صورة أو فيديو", "مقطعان", "صور وفيديوهات", "صورة وفيديو"))
                            .font(.caption)
                            .foregroundStyle(Palette.inkSoft)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            NavigationLink(value: index) {
                                AlbumCell(item: item)
                            }
                            .buttonStyle(.pressable)
                            .matchedTransitionSource(id: item.id, in: zoom)
                            .reveal(min(index, 8))
                        }
                    }
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(moment.date?.longText ?? tr("Moment", "لحظة"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Close", "إغلاق")) { dismiss() } }
            }
            .navigationDestination(for: Int.self) { index in
                MediaGalleryView(items: items, start: index)
                    .navigationTransition(.zoom(sourceID: items[min(index, items.count - 1)].id, in: zoom))
            }
        }
    }
}

private struct AlbumCell: View {
    let item: StoryItem

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = item.image(maxSide: 500) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Palette.sunken
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                if item.kind == .video {
                    Label(Self.clock(item.duration), systemImage: "play.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.4), radius: 4)
                        .padding(7)
                }
            }
    }

    static func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Every photo and video of a moment, one at a time, edge to edge.
struct MediaGalleryView: View {
    let items: [StoryItem]
    @State private var selection: Int

    init(items: [StoryItem], start: Int) {
        self.items = items
        _selection = State(initialValue: start)
    }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                GalleryPage(item: item, active: index == selection)
                    .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: items.count > 1 ? .automatic : .never))
        .background(Color.black.ignoresSafeArea())
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct GalleryPage: View {
    let item: StoryItem
    let active: Bool

    @State private var player: AVPlayer?
    @State private var zoom: CGFloat = 1

    var body: some View {
        Group {
            switch item.kind {
            case .photo:
                if let image = item.image(maxSide: 2400) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(zoom)
                        .gesture(MagnifyGesture()
                            .onChanged { zoom = max(1, min($0.magnification, 4)) }
                            .onEnded { _ in withAnimation(Motion.snappy) { zoom = 1 } })
                }
            case .video:
                if let player {
                    VideoPlayer(player: player)
                } else if let poster = item.image(maxSide: 1600) {
                    Image(uiImage: poster).resizable().scaledToFit()
                        .overlay { ProgressView().tint(.white) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: active) {
            guard item.kind == .video else { return }
            if active {
                if player == nil, let media = item.media, let url = await VideoCache.url(for: media) {
                    try? AVAudioSession.sharedInstance().setCategory(.playback)
                    player = AVPlayer(url: url)
                }
                player?.play()
            } else {
                player?.pause()
            }
        }
        .onDisappear { player?.pause() }
    }
}
