import CoreData
import SwiftUI
import UIKit

// "Osama's film": the family's photos cut into a short film, in time with music.
//
//  FilmModel      what goes in (photos, words, template, track) and the cut: which shot, when, how long
//  FilmCanvas     drawing tools for one frame (photos on the GPU, type and line art on top)
//  FilmScenes     the four templates
//  FilmSound      the music, laid out bar by bar to fit the cut, with the sound of the family's own clips
//  FilmPlayer     live preview and export
//  FilmStudio     the screens
//
// A frame is a pure function of the plan and the time, so the preview, a still and the exported file
// are always the same film.

// MARK: - Templates

enum FilmStyle: String, CaseIterable, Identifiable, Codable {
    case cinema, story, night, joy
    var id: String { rawValue }

    var title: String {
        switch self {
        case .cinema: return tr("Cinema", "سينما")
        case .story: return tr("Storybook", "الحكاية")
        case .night: return tr("Night sky", "سماء الليل")
        case .joy: return tr("Joy", "فرح")
        }
    }

    var line: String {
        switch self {
        case .cinema: return tr("Warm light, slow camera, big feelings", "ضوء دافئ وكاميرا هادئة ومشاعر كبيرة")
        case .story: return tr("One thread runs through every page", "خيط واحد يمرّ بكل صفحة")
        case .night: return tr("A lullaby under a growing moon", "تهويدة تحت قمر يكبر")
        case .joy: return tr("Quick, colourful, made for sharing", "سريع وملوّن وجاهز للمشاركة")
        }
    }

    var track: FilmTrack {
        switch self {
        case .cinema: return .light
        case .story: return .thread
        case .night: return .moon
        case .joy: return .hop
        }
    }

    /// How long an ordinary shot wants to stay.
    var pace: Double {
        switch self {
        case .cinema: return 3.4
        case .story: return 3.9
        case .night: return 3.5
        case .joy: return 2.0
        }
    }

    func opening(isGirl: Bool) -> String {
        switch self {
        case .cinema: return tr("A film about", "فيلم عن")
        case .story: return tr("Once upon a time, there was", isGirl ? "كان يا ما كان، كانت هناك" : "كان يا ما كان، كان هناك")
        case .night: return tr("One quiet night, along came", isGirl ? "في ليلة هادئة وصلت" : "في ليلة هادئة وصل")
        case .joy: return tr("Say hello to", "سلّموا على")
        }
    }

    func closing(name: String, isGirl: Bool) -> String {
        switch self {
        case .cinema: return tr("And this is only the beginning", "وهذه البداية فقط")
        case .story: return tr("…and the story goes on", "والحكاية مستمرة…")
        case .night: return tr("Sleep well, little one. We love you.", isGirl ? "نامي بسلام يا صغيرتي، نحبك" : "نم بسلام يا صغيري، نحبك")
        case .joy: return tr("We love you, \(name)!", "نحبك يا \(name)!")
        }
    }
}

// MARK: - Music

/// Original pieces written for the app. Each has an opening, four-bar sections and an ending.
enum FilmTrack: String, CaseIterable, Identifiable, Codable {
    case light, thread, moon, hop
    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return tr("First light", "أول ضوء")
        case .thread: return tr("The thread", "الخيط")
        case .moon: return tr("Little moon", "قمر صغير")
        case .hop: return tr("Hop", "نطّة")
        }
    }

    var mood: String {
        switch self {
        case .light: return tr("Piano and strings", "بيانو ووتريات")
        case .thread: return tr("Music box waltz", "فالس صندوق الموسيقى")
        case .moon: return tr("Celesta lullaby", "تهويدة ناعمة")
        case .hop: return tr("Ukulele and claps", "يوكوليلي وتصفيق")
        }
    }

    var symbol: String {
        switch self {
        case .light: return "pianokeys"
        case .thread: return "music.note"
        case .moon: return "moon.stars"
        case .hop: return "hands.clap"
        }
    }

    var file: String { "film-\(rawValue)" }
    var beat: Double {
        switch self {
        case .light, .moon: return 60.0 / 72
        case .thread: return 60.0 / 90
        case .hop: return 0.5
        }
    }
    var bar: Double { beat * (self == .thread ? 3 : 4) }
    /// Cuts land on this grid: a whole bar in the waltz, half a bar in the others.
    var step: Double { self == .thread ? bar : bar / 2 }
    var stepsPerSection: Int { self == .thread ? 4 : 8 }

    /// Where each section starts in the file and how long it lasts, in samples at 44.1 kHz.
    func section(_ name: String) -> (start: Int, length: Int) {
        let short = self == .thread || self == .hop
        let half = short ? 176_400 : 294_000, tail = 132_300
        let full = half * 2
        switch name {
        case "I": return (4_410, half)
        case "A1": return (4_410 + half + tail, full)
        case "A2": return (4_410 + half + full + tail * 2, full)
        case "B1": return (4_410 + half + full * 2 + tail * 3, full)
        case "B2": return (4_410 + half + full * 3 + tail * 4, full)
        default: return (4_410 + half + full * 4 + tail * 5, half)
        }
    }

    /// The body of the piece for a film with this many sections: always builds, always ends on its peak.
    static func form(_ count: Int) -> [String] {
        switch count {
        case ...1: return ["B2"]
        case 2: return ["A1", "B2"]
        case 3: return ["A1", "B1", "B2"]
        case 4: return ["A1", "A2", "B1", "B2"]
        case 5: return ["A1", "A2", "B1", "A2", "B2"]
        case 6: return ["A1", "A2", "B1", "B2", "B1", "B2"]
        case 7: return ["A1", "A2", "B1", "B2", "A2", "B1", "B2"]
        default: return ["A1", "A2"] + form(count - 2)
        }
    }
}

// MARK: - Material

/// One photo or clip that can be in the film.
struct FilmPick: Identifiable, Equatable {
    let id: String
    let date: Date
    /// Written on the film: the first's name, or the parent's own short note.
    let title: String
    let age: String
    let months: Int
    let isFirst: Bool
    let favorite: Bool
    let icon: BMIcon?
    let still: Data?
    /// Set for clips.
    let clip: NSManagedObjectID?
    let seconds: Double

    static func == (a: FilmPick, b: FilmPick) -> Bool { a.id == b.id && a.title == b.title && a.still?.count == b.still?.count }

    var score: Double { (isFirst ? 3 : 0) + (favorite ? 2 : 0) + (clip != nil ? 1.5 : 0) + (title.isEmpty ? 0 : 1) }
}

@MainActor
enum FilmMaterial {
    static let least = 3
    static let most = 24
    static let ideal = 14

    /// Everything the family saved with a picture, oldest first, without repeats.
    static func gather(_ baby: Baby) -> [FilmPick] {
        let birth = baby.birth
        var out: [FilmPick] = []
        func age(_ d: Date) -> String { tr("At \(BabyAge.text(birthDate: birth, at: d))", "بعمر \(BabyAge.text(birthDate: birth, at: d))") }
        func months(_ d: Date) -> Int { max(0, Calendar.current.dateComponents([.month], from: birth, to: d).month ?? 0) }

        for f in baby.firstList {
            guard let photo = f.photo else { continue }
            let d = f.date ?? f.createdAt ?? birth
            out.append(FilmPick(id: "f-" + (f.uuid?.uuidString ?? f.cacheKey), date: d, title: f.title, age: age(d), months: months(d),
                                isFirst: true, favorite: false, icon: f.icon, still: photo, clip: nil, seconds: 0))
        }
        for m in baby.momentList {
            let d = m.date ?? m.createdAt ?? birth
            let note = (m.note ?? "").components(separatedBy: .newlines).first?.trimmingCharacters(in: .whitespaces) ?? ""
            for (i, item) in m.storyItems.enumerated() where item.still != nil {
                let key = item.media?.uuid?.uuidString ?? "\(m.uuid?.uuidString ?? m.cacheKey)-\(i)"
                out.append(FilmPick(id: "m-" + key, date: d.addingTimeInterval(Double(i)), title: i == 0 && note.count <= 46 ? note : "",
                                    age: age(d), months: months(d), isFirst: false, favorite: m.isFavorite, icon: nil, still: item.still,
                                    clip: item.kind == .video ? item.media?.objectID : nil, seconds: item.duration))
            }
        }
        out.sort { $0.date < $1.date }
        guard !ScreenshotMode.isActive else { return out }
        // The same photo is often saved as a first and as a moment: keep the one with the most to say.
        var best: [Int: Int] = [:]
        for (i, p) in out.enumerated() {
            let print = p.still.map { $0.count &* 31 &+ $0.suffix(64).reduce(0) { $0 &* 131 &+ Int($1) } } ?? i
            if let j = best[print] { if p.score > out[j].score { best[print] = i } } else { best[print] = i }
        }
        let keep = Set(best.values)
        return out.enumerated().filter { keep.contains($0.offset) }.map(\.element)
    }

    /// The director's own choice: spread over the baby's life, the best of each stretch of time.
    static func choose(_ all: [FilmPick]) -> [FilmPick] {
        guard all.count > ideal else { return all }
        return (0..<ideal).compactMap { b in
            let range = (b * all.count / ideal)..<((b + 1) * all.count / ideal)
            return all[range].max { $0.score < $1.score }
        }
    }
}

// MARK: - What the parent chose

struct FilmSettings: Codable, Equatable {
    var style: FilmStyle = .cinema
    var track: FilmTrack?
    /// nil: the director chooses.
    var picks: [String]?
    var opening: String?
    var closing: String?
    var showsMark = true

    private static func key(_ baby: Baby) -> String { "film.settings." + (baby.uuid?.uuidString ?? "baby") }

    static func load(_ baby: Baby) -> FilmSettings {
        guard let data = UserDefaults.standard.data(forKey: key(baby)),
              let saved = try? JSONDecoder().decode(FilmSettings.self, from: data) else { return FilmSettings() }
        return saved
    }

    func save(_ baby: Baby) {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key(baby)) }
    }
}

// MARK: - The cut

struct FilmShot {
    let pick: FilmPick
    let index: Int
    var start: Double
    var length: Double
    /// Grid steps this shot lasts.
    var steps: Int
    /// The age is written only when it has changed since the last time it was shown.
    var showsAge: Bool
    var end: Double { start + length }
}

struct FilmPlan {
    let style: FilmStyle
    let track: FilmTrack
    let name: String
    let isGirl: Bool
    let opening: String
    let openingSub: String
    let closing: String
    let mark: String?
    let shots: [FilmShot]
    let sections: [String]
    /// The first shot starts here, the last one ends at `bodyEnd`.
    let bodyStart: Double
    let bodyEnd: Double
    let duration: Double

    var signature: String {
        ([style.rawValue, track.rawValue, name, opening, openingSub, closing, mark ?? "-", L10n.code]
            + shots.map { "\($0.pick.id)|\($0.pick.title)|\($0.steps)|\($0.pick.still?.count ?? 0)" }).joined(separator: "~")
    }
}

enum FilmDirector {
    private struct Slot { let pick: FilmPick; var steps: Int; let least: Int; let priority: Int }

    static func cut(_ picks: [FilmPick], settings: FilmSettings, name: String, birth: Date, isGirl: Bool) -> FilmPlan {
        let style = settings.style
        let track = settings.track ?? style.track
        let normal = max(1, Int((style.pace / track.step).rounded()))
        let slots: [Slot] = picks.enumerated().map { i, p in
            let quick = style == .joy && !p.isFirst && p.clip == nil && p.title.isEmpty
            let hero = p.clip != nil || (p.isFirst && style != .story)
            let steps = quick ? max(1, normal / 2) : hero ? normal + 1 : normal
            let priority = (p.clip != nil ? 4 : 0) + (p.isFirst ? 3 : 0) + (i == picks.count - 1 ? 2 : 0) + (i == 0 ? 2 : 0)
            return Slot(pick: p, steps: steps, least: quick ? 1 : max(1, normal - 1), priority: priority)
        }
        let fitted = fit(slots, perSection: track.stepsPerSection, longest: Int(78 / (track.bar * 4)))

        let start = track.bar * 2
        var t = start
        var lastMonths = -1
        var shots: [FilmShot] = []
        for (i, slot) in fitted.slots.enumerated() {
            let length = Double(slot.steps) * track.step
            let newAge = slot.pick.months != lastMonths
            if newAge { lastMonths = slot.pick.months }
            shots.append(FilmShot(pick: slot.pick, index: i, start: t, length: length, steps: slot.steps,
                                  showsAge: newAge || slot.pick.isFirst))
            t += length
        }
        let opening = (settings.opening ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let closing = (settings.closing ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return FilmPlan(style: style, track: track, name: name, isGirl: isGirl,
                        opening: opening.isEmpty ? style.opening(isGirl: isGirl) : opening,
                        openingSub: birth.longText,
                        closing: closing.isEmpty ? style.closing(name: name, isGirl: isGirl) : closing,
                        mark: settings.showsMark ? "BabyMeter" : nil,
                        shots: shots, sections: FilmTrack.form(fitted.sections),
                        bodyStart: start, bodyEnd: t, duration: t + track.bar * 2 + 1.6)
    }

    /// Stretches or tightens shots until they fill whole musical sections exactly.
    private static func fit(_ input: [Slot], perSection: Int, longest: Int) -> (slots: [Slot], sections: Int) {
        var slots = input
        func total() -> Int { slots.reduce(0) { $0 + $1.steps } }
        var sections = max(2, Int((Double(total()) / Double(perSection)).rounded()))
        sections = min(sections, max(2, longest))
        var target = sections * perSection
        let order = slots.indices.sorted { slots[$0].priority != slots[$1].priority ? slots[$0].priority > slots[$1].priority : $0 < $1 }
        guard !order.isEmpty else { return ([], 2) }
        // Too long: shorten the shots with the least to say.
        while total() > target {
            guard let i = order.reversed().filter({ slots[$0].steps > slots[$0].least }).max(by: { slots[$0].steps < slots[$1].steps }) else {
                sections += 1
                target = sections * perSection
                break
            }
            slots[i].steps -= 1
        }
        // Too short: give the most important ones another breath, evenly.
        var n = 0
        while total() < target {
            let least = slots.map(\.steps).min() ?? 1
            let open = order.filter { slots[$0].steps <= least + 1 }
            slots[open[n % open.count]].steps += 1
            n += 1
        }
        return (slots, sections)
    }
}
