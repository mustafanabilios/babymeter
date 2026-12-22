import SwiftUI

// MARK: - Stills

/// One frame of each template with the family's own photos, for the covers in Memories and the studio.
@MainActor
enum FilmStills {
    private static let cache = NSCache<NSString, UIImage>()
    private static let queue = DispatchQueue(label: "babymeter.film.stills", qos: .userInitiated)

    static func cached(_ plan: FilmPlan) -> UIImage? { cache.object(forKey: plan.signature as NSString) }

    static func make(_ plan: FilmPlan, width: Int = 420) async -> UIImage? {
        if let hit = cached(plan) { return hit }
        guard let shot = plan.shots.filter({ $0.length > 1.4 }).max(by: { $0.pick.score < $1.pick.score }) ?? plan.shots.first else { return nil }
        let t = shot.start + min(shot.length * 0.62, 2.3)
        let image: UIImage? = await withCheckedContinuation { done in
            queue.async { done.resume(returning: FilmRenderer(plan: plan, clips: [:], pixelWidth: width, keep: 3).still(at: t)) }
        }
        if let image { cache.setObject(image, forKey: plan.signature as NSString) }
        return image
    }
}

private struct FilmCover: View {
    let plan: FilmPlan
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Palette.sunken
            if let image = FilmStills.cached(plan) ?? image {
                Image(uiImage: image).resizable().scaledToFill().transition(.opacity)
            } else {
                ProgressView()
            }
        }
        .task(id: plan.signature) {
            let made = await FilmStills.make(plan)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { image = made }
        }
    }
}

extension Baby {
    var filmTitle: String { tr("\(displayName)'s film", "فيديو \(displayName)") }
}

// MARK: - In Memories

/// The film between Moments and Firsts: four covers made from the family's own photos.
struct FilmPane: View {
    @ObservedObject var baby: Baby
    let width: CGFloat
    let addMoment: () -> Void
    let open: (FilmStyle) -> Void

    @Environment(PlusStore.self) private var store
    @State private var picks: [FilmPick] = []
    @State private var centred: FilmStyle? = .cinema
    @State private var loaded = false

    private var cardWidth: CGFloat { min(320, max(200, width * 0.64)) }

    var body: some View {
        VStack(spacing: 18) {
            if loaded, picks.count < FilmMaterial.least {
                empty
            } else {
                SectionHeader(title: baby.filmTitle,
                              subtitle: tr("Your photos as a short film, in time with music", "صوركم في فيلم قصير على إيقاع الموسيقى"))
                    .padding(.horizontal, Metrics.pad)
                    .readableWidth()
                covers
                VStack(spacing: 12) {
                    Button { open(centred ?? .cinema) } label: {
                        Label(tr("Watch the film", "شاهد الفيلم"), systemImage: "play.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Text(store.isPremium
                         ? tr("Made on your phone. Your photos stay with you.", "يُصنع على هاتفك، وصورك تبقى عندك.")
                         : tr("Part of Plus. The opening is on us.", "ضمن بلس، والبداية هدية منا."))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkFaint)
                }
                .padding(.horizontal, Metrics.pad)
                .readableWidth()
            }
        }
        .padding(.bottom, 30)
        .task(id: "\(baby.momentList.count)-\(baby.firstList.count)-\(baby.allPhotos.count)") {
            picks = FilmMaterial.choose(FilmMaterial.gather(baby))
            loaded = true
        }
    }

    private var covers: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 16) {
                ForEach(FilmStyle.allCases) { style in
                    Button { Haptics.tap(); open(style) } label: { cover(style) }
                        .buttonStyle(.pressable)
                        .id(style)
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, 18)
        }
        .contentMargins(.horizontal, max(Metrics.pad, (width - cardWidth) / 2), for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $centred, anchor: .center)
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: centred)
    }

    private func cover(_ style: FilmStyle) -> some View {
        ZStack(alignment: .bottomLeading) {
            if picks.isEmpty {
                Palette.sunken
            } else {
                FilmCover(plan: FilmDirector.cut(picks, settings: FilmSettings(style: style), name: baby.displayName, birth: baby.birth, isGirl: baby.isGirl))
            }
        }
        .frame(width: cardWidth, height: cardWidth * 16 / 9)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            Image(systemName: "play.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 62, height: 62)
                .background(.black.opacity(0.34), in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1))
        }
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 1) {
                Text(style.title).font(.serif(.headline, weight: .bold))
                Text(style.line).font(.caption2).opacity(0.85).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(12)
        }
        .softShadow(cornerRadius: 30, opacity: 0.12, radius: 20, y: 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(style.title)
        .accessibilityHint(style.line)
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "film.stack").font(.system(size: 44)).foregroundStyle(Palette.clay.opacity(0.7))
            Text(baby.filmTitle).font(.serif(.title2)).foregroundStyle(Palette.ink)
            Text(tr("Add at least three photos to Memories and they become a short film with music.",
                    "أضف ثلاث صور على الأقل إلى الذكريات لتصبح فيلمًا قصيرًا مع موسيقى."))
                .font(.subheadline)
                .foregroundStyle(Palette.inkSoft)
                .multilineTextAlignment(.center)
            Button(tr("Add a moment", "أضف لحظة"), action: addMoment)
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 6)
        }
        .card(padding: 26)
        .padding(.horizontal, Metrics.pad)
        .readableWidth()
    }
}

// MARK: - The studio

struct FilmStudio: View {
    @ObservedObject var baby: Baby
    let startStyle: FilmStyle

    @Environment(AppState.self) private var state
    @Environment(PlusStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    @State private var settings = FilmSettings()
    @State private var all: [FilmPick] = []
    @State private var player = FilmPlayer()
    @State private var showPhotos = false
    @State private var showWords = false
    @State private var export: FilmExport?
    @State private var exportProgress = 0.0
    @State private var finished: (signature: String, url: URL)?
    @State private var failed = false

    private var chosen: [FilmPick] {
        guard let ids = settings.picks else { return FilmMaterial.choose(all) }
        let set = Set(ids)
        let list = all.filter { set.contains($0.id) }
        return list.count >= FilmMaterial.least ? list : FilmMaterial.choose(all)
    }

    private func plan(_ style: FilmStyle? = nil) -> FilmPlan {
        var s = settings
        if let style { s.style = style }
        return FilmDirector.cut(chosen, settings: s, name: baby.displayName, birth: baby.birth, isGirl: baby.isGirl)
    }

    var body: some View {
        VStack(spacing: 12) {
            header
            stage
            progressLine
            templates
            tools
            shareButton
        }
        .padding(.horizontal, Metrics.pad)
        .padding(.bottom, 8)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .background { PaperBackground().ignoresSafeArea() }
        .onAppear {
            guard all.isEmpty else { return }
            settings = FilmSettings.load(baby)
            settings.style = startStyle
            all = FilmMaterial.gather(baby)
            player.onLimit = { state.paywallReason = .film }
        }
        .task(id: all.isEmpty ? "" : plan().signature) {
            guard !all.isEmpty else { return }
            // Typing or tapping quickly through templates only builds the last one.
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            let made = plan()
            player.limit = store.isPremium || ScreenshotMode.isActive ? nil : tasteEnd(made)
            await player.load(made, context: baby.managedObjectContext, autoplay: !showPhotos && !showWords)
        }
        .onChange(of: settings) { _, new in new.save(baby) }
        .onChange(of: store.isPremium) { _, plus in if plus { player.limit = nil } }
        .onChange(of: phase) { _, new in if new != .active { player.pause() } }
        .onChange(of: state.paywallReason == nil) { _, closed in if !closed { player.pause() } }
        .onDisappear {
            player.close()
            export?.cancel()
        }
        .sheet(isPresented: $showPhotos) {
            FilmPhotoPicker(all: all, chosen: Set(chosen.map(\.id)), isAuto: settings.picks == nil) { settings.picks = $0 }
        }
        .sheet(isPresented: $showWords) {
            FilmWords(settings: $settings, name: baby.displayName, isGirl: baby.isGirl)
        }
        .alert(tr("The film didn't finish", "لم يكتمل الفيلم"), isPresented: $failed) {
            Button(tr("OK", "حسنًا"), role: .cancel) {}
        } message: {
            Text(tr("Keep BabyMeter open while it's being made, and make sure your phone has some free space.",
                    "أبقِ BabyMeter مفتوحًا أثناء صنع الفيلم، وتأكد من وجود مساحة فارغة على هاتفك."))
        }
        .paywallHost()
    }

    /// Without Plus: the title and the first two pages, then the invitation.
    private func tasteEnd(_ plan: FilmPlan) -> Double { plan.shots.count > 1 ? plan.shots[1].end - 0.4 : plan.bodyEnd }

    private var header: some View {
        ZStack {
            Text(baby.filmTitle)
                .font(.serif(.headline, weight: .bold))
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .padding(.horizontal, 56)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Palette.ink)
                        .frame(width: 40, height: 40)
                        .background(Palette.surface, in: Circle())
                }
                .accessibilityLabel(tr("Close", "إغلاق"))
                Spacer()
            }
        }
        .frame(height: 48)
    }

    private var stage: some View {
        FilmStageView(player: player)
            .aspectRatio(9.0 / 16, contentMode: .fit)
            .overlay {
                if !player.isReady {
                    ZStack {
                        if !all.isEmpty { FilmCover(plan: plan()) } else { Palette.sunken }
                        Color.black.opacity(0.18)
                        ProgressView().tint(.white)
                    }
                    .transition(.opacity)
                } else if !player.isPlaying, export == nil {
                    Image(systemName: player.ended ? "arrow.counterclockwise" : "play.fill")
                        .font(.title)
                        .foregroundStyle(.white)
                        .frame(width: 74, height: 74)
                        .background(.black.opacity(0.4), in: Circle())
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
            }
            .overlay { if export != nil { making } }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .softShadow(cornerRadius: 28, opacity: 0.16, radius: 22, y: 12)
            .contentShape(Rectangle())
            .onTapGesture {
                guard export == nil else { return }
                Haptics.tap()
                player.toggle()
            }
            .animation(.easeOut(duration: 0.2), value: player.isPlaying)
            .animation(.easeOut(duration: 0.3), value: player.isReady)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(baby.filmTitle)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { player.toggle() }
    }

    private var making: some View {
        ZStack {
            Color.black.opacity(0.58)
            VStack(spacing: 16) {
                ZStack {
                    Circle().stroke(.white.opacity(0.2), lineWidth: 6)
                    Circle().trim(from: 0, to: exportProgress)
                        .stroke(Color(light: 0xFFC98A, dark: 0xFFC98A), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(exportProgress * 100))%").font(.headline.monospacedDigit()).foregroundStyle(.white)
                }
                .frame(width: 92, height: 92)
                Text(tr("Making your film…", "نصنع فيلمكم…")).font(.serif(.title3)).foregroundStyle(.white)
                Text(tr("Keep the app open for a moment", "أبقِ التطبيق مفتوحًا لحظات")).font(.footnote).foregroundStyle(.white.opacity(0.8))
                Button(tr("Cancel", "إلغاء")) { export?.cancel() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.top, 4)
            }
            .padding()
        }
        .transition(.opacity)
    }

    /// Drag anywhere along it to move through the film.
    private var progressLine: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.hairline).frame(height: 5)
                Capsule().fill(Palette.clay).frame(width: max(5, geo.size.width * player.progress), height: 5)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                let x = L10n.isArabic ? geo.size.width - g.location.x : g.location.x
                seek(max(0, min(1, x / max(1, geo.size.width))))
            })
        }
        .frame(height: 22)
        .accessibilityHidden(true)
    }

    private func seek(_ f: Double) {
        guard let plan = player.plan else { return }
        let top = store.isPremium ? 1 : tasteEnd(plan) / plan.duration - 0.01
        player.seek(min(f, top))
    }

    private var templates: some View {
        HStack(spacing: 10) {
            ForEach(FilmStyle.allCases) { style in
                let on = settings.style == style
                Button {
                    guard !on else { return }
                    Haptics.select()
                    settings.style = style
                } label: {
                    VStack(spacing: 5) {
                        ZStack {
                            if all.isEmpty { Palette.sunken } else { FilmCover(plan: plan(style)) }
                        }
                        .frame(height: 66)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(on ? Palette.clay : Palette.hairline, lineWidth: on ? 3 : 0.5))
                        Text(style.title)
                            .font(.caption.weight(on ? .bold : .medium))
                            .foregroundStyle(on ? Palette.clay : Palette.inkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .animation(Motion.snappy, value: settings.style)
        .disabled(export != nil)
    }

    private var tools: some View {
        HStack(spacing: 10) {
            Menu {
                Picker(tr("Music", "الموسيقى"), selection: Binding(get: { settings.track ?? settings.style.track }, set: { settings.track = $0 })) {
                    ForEach(FilmTrack.allCases) { track in
                        Label { Text(track.title); Text(track.mood) } icon: { Image(systemName: track.symbol) }.tag(track)
                    }
                }
                if settings.track != nil {
                    Button { settings.track = nil } label: { Label(tr("Match the template", "حسب القالب"), systemImage: "wand.and.stars") }
                }
            } label: { tool("music.note", tr("Music", "الموسيقى")) }
            Button { player.pause(); showPhotos = true } label: { tool("photo.on.rectangle", tr("Photos", "الصور")) }
            Button { player.pause(); showWords = true } label: { tool("textformat", tr("Words", "الكلمات")) }
        }
        .disabled(export != nil || all.isEmpty)
    }

    private func tool(_ symbol: String, _ title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.subheadline.weight(.semibold))
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(Palette.ink)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(Palette.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.5))
        .contentShape(Capsule())
    }

    private var shareButton: some View {
        Button { share() } label: {
            Label(tr("Save or share", "احفظ أو شارك"), systemImage: store.isPremium ? "square.and.arrow.up" : "lock.fill")
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(export != nil || !player.isReady)
    }

    private func share() {
        Haptics.tap()
        player.pause()
        state.requirePlus(.film, isPremium: store.isPremium) {
            guard let reel = player.reel else { return }
            let signature = reel.plan.signature
            if let finished, finished.signature == signature, FileManager.default.fileExists(atPath: finished.url.path) {
                present(finished.url)
                return
            }
            let job = FilmExport()
            exportProgress = 0
            withAnimation(.easeOut(duration: 0.2)) { export = job }
            UIApplication.shared.isIdleTimerDisabled = true
            Task {
                do {
                    let url = try await Task.detached(priority: .userInitiated) {
                        try await job.run(reel, name: baby.filmTitle) { p in Task { @MainActor in exportProgress = max(exportProgress, p) } }
                    }.value
                    finished = (signature, url)
                    done()
                    Haptics.celebrate()
                    present(url)
                } catch FilmExport.Failure.cancelled {
                    done()
                } catch {
                    done()
                    failed = true
                }
            }
        }
    }

    private func done() {
        UIApplication.shared.isIdleTimerDisabled = false
        withAnimation(.easeOut(duration: 0.2)) { export = nil }
    }

    private func present(_ url: URL) {
        ShareSheet.present([url]) { shared in
            if shared { ReviewPrompt.shared.happyMoment(weight: 2, after: 1.2) }
        }
    }
}

// MARK: - Choosing photos

private struct FilmPhotoPicker: View {
    let all: [FilmPick]
    let isAuto: Bool
    let save: ([String]?) -> Void
    @State private var chosen: Set<String>
    @State private var auto: Bool
    @Environment(\.dismiss) private var dismiss

    init(all: [FilmPick], chosen: Set<String>, isAuto: Bool, save: @escaping ([String]?) -> Void) {
        self.all = all
        self.isAuto = isAuto
        self.save = save
        _chosen = State(initialValue: chosen)
        _auto = State(initialValue: isAuto)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(tr("\(chosen.count) in the film. Choose \(FilmMaterial.least) to \(FilmMaterial.most); they play in the order they happened.",
                            "\(chosen.count) في الفيلم. اختر من \(FilmMaterial.least) إلى \(FilmMaterial.most)، وتُعرض بترتيب حدوثها."))
                        .font(.footnote)
                        .foregroundStyle(Palette.inkSoft)
                    Button {
                        Haptics.tap()
                        chosen = Set(FilmMaterial.choose(all).map(\.id))
                        auto = true
                    } label: { Label(tr("Choose for me", "اختر لي"), systemImage: "wand.and.stars") }
                        .buttonStyle(SoftButtonStyle())
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(all) { pick in cell(pick) }
                    }
                }
                .padding(Metrics.pad)
                .readableWidth()
            }
            .screenBackground()
            .navigationTitle(tr("Photos", "الصور"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Done", "تم")) {
                        save(auto ? nil : all.map(\.id).filter(chosen.contains))
                        dismiss()
                    }
                    .disabled(chosen.count < FilmMaterial.least)
                }
            }
        }
    }

    private func cell(_ pick: FilmPick) -> some View {
        let on = chosen.contains(pick.id)
        return Button {
            Haptics.select()
            auto = false
            if on { chosen.remove(pick.id) } else if chosen.count < FilmMaterial.most { chosen.insert(pick.id) } else { Haptics.warning() }
        } label: {
            Color.clear
                .aspectRatio(0.8, contentMode: .fit)
                .overlay { StoredPhoto(data: pick.still, key: "film-" + pick.id, maxSide: 360) { Palette.sunken } }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .opacity(on ? 1 : 0.45)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, on ? Palette.clay : .white.opacity(0.4))
                        .padding(7)
                }
                .overlay(alignment: .bottomLeading) {
                    if pick.clip != nil {
                        Image(systemName: "video.fill").font(.caption).foregroundStyle(.white).padding(8)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pick.title.isEmpty ? pick.age : pick.title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - The words

private struct FilmWords: View {
    @Binding var settings: FilmSettings
    let name: String
    let isGirl: Bool
    @State private var opening = ""
    @State private var closing = ""
    @State private var mark = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section(tr("Before the name", "قبل الاسم")) {
                    TextField(settings.style.opening(isGirl: isGirl), text: $opening, axis: .vertical).lineLimit(1...2)
                }
                Section {
                    TextField(settings.style.closing(name: name, isGirl: isGirl), text: $closing, axis: .vertical).lineLimit(1...4)
                } header: {
                    Text(tr("Last words", "الكلمة الأخيرة"))
                } footer: {
                    Text(tr("A line from you to \(name), to watch one day. Leave it empty for the template's own words.",
                            "كلمة منكم إلى \(name) \(isGirl ? "تشاهدها" : "يشاهدها") يومًا ما. اتركها فارغة لاستخدام كلمات القالب."))
                }
                Section { Toggle(tr("“Made with BabyMeter” at the end", "«صُنع في BabyMeter» في النهاية"), isOn: $mark) }
            }
            .scrollContentBackground(.hidden)
            .background { PaperBackground().ignoresSafeArea() }
            .navigationTitle(tr("Words", "الكلمات"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "إلغاء")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tr("Done", "تم")) {
                        settings.opening = opening.isEmpty ? nil : String(opening.prefix(60))
                        settings.closing = closing.isEmpty ? nil : String(closing.prefix(120))
                        settings.showsMark = mark
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            opening = settings.opening ?? ""
            closing = settings.closing ?? ""
            mark = settings.showsMark
        }
    }
}

// MARK: - Simulator checks

/// Used only by the screenshot workflow: renders stills and a finished file of every template, to look at.
struct FilmTestView: View {
    @ObservedObject var baby: Baby
    @State private var status = "…"

    var body: some View {
        Text(status).padding().task { await run() }
    }

    @MainActor
    private func run() async {
        guard let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("film") else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let picks = FilmMaterial.choose(FilmMaterial.gather(baby))
        var log = "picks \(picks.count)\n"
        for style in FilmStyle.allCases where ScreenshotMode.filmStyle == nil || ScreenshotMode.filmStyle == style.rawValue {
            let plan = FilmDirector.cut(picks, settings: FilmSettings(style: style), name: baby.displayName, birth: baby.birth, isGirl: baby.isGirl)
            log += "\(style.rawValue) \(plan.track.rawValue) duration \(plan.duration) sections \(plan.sections) shots "
            log += plan.shots.map { String(format: "%.1f+%.1f", $0.start, $0.length) }.joined(separator: " ") + "\n"
            var times = [0.8, 2.2, plan.bodyStart - 0.9, plan.bodyStart]
            for shot in plan.shots.prefix(6) { times += [shot.start + 0.5, shot.start + shot.length * 0.6, shot.end - 0.15] }
            times += [plan.bodyEnd + 0.6, plan.bodyEnd + 1.6, plan.bodyEnd + 2.8, plan.duration - 1.3]
            let wanted = times
            await Task.detached {
                let renderer = FilmRenderer(plan: plan, clips: [:], pixelWidth: 360)
                for (i, t) in wanted.enumerated() {
                    try? renderer.still(at: t)?.jpegData(compressionQuality: 0.85)?.write(to: folder.appendingPathComponent(String(format: "%@-%02d.jpg", style.rawValue, i)))
                }
            }.value
            status = "\(style.rawValue) stills"
            let begin = Date()
            let reel = await FilmReel.prepare(plan, context: baby.managedObjectContext)
            do {
                let url = try await FilmExport().run(reel, name: style.rawValue, pixelWidth: ScreenshotMode.filmStyle == nil ? 540 : 1080) { _ in }
                try? FileManager.default.removeItem(at: folder.appendingPathComponent("\(style.rawValue).mp4"))
                try FileManager.default.copyItem(at: url, to: folder.appendingPathComponent("\(style.rawValue).mp4"))
                log += "\(style.rawValue) exported in \(Date().timeIntervalSince(begin)) s\n"
            } catch {
                log += "\(style.rawValue) export failed: \(error)\n"
            }
            try? log.write(to: folder.appendingPathComponent("log.txt"), atomically: true, encoding: .utf8)
        }
        try? "done".write(to: folder.appendingPathComponent("done.txt"), atomically: true, encoding: .utf8)
        status = "done"
    }
}
