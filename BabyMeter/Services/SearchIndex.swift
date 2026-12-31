import CoreData
import CoreSpotlight
import CryptoKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Matching text the way parents type it

/// Folds text so a search finds what the parent meant, in Arabic or English:
/// case, diacritics and harakat are ignored, أ إ آ ٱ → ا, ة → ه, ى → ي, ؤ → و, ئ → ي,
/// the tatweel goes, and Arabic-Indic digits become 0–9.
enum SearchText {
    static func fold(_ text: String) -> String {
        let s = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
        var out = String.UnicodeScalarView()
        for u in s.unicodeScalars {
            let v = u.value
            // Tatweel, harakat (and a separate hamza mark), superscript alef: dropped.
            if v == 0x0640 || (0x064B...0x065F).contains(v) || v == 0x0670 { continue }
            switch v {
            case 0x0622, 0x0623, 0x0625, 0x0671: out.append(Unicode.Scalar(0x0627)!)   // آ أ إ ٱ → ا
            case 0x0629: out.append(Unicode.Scalar(0x0647)!)                           // ة → ه
            case 0x0649, 0x0626: out.append(Unicode.Scalar(0x064A)!)                   // ى ئ → ي
            case 0x0624: out.append(Unicode.Scalar(0x0648)!)                           // ؤ → و
            case 0x0660...0x0669: out.append(Unicode.Scalar(v - 0x0660 + 0x30)!)       // ٠–٩
            case 0x06F0...0x06F9: out.append(Unicode.Scalar(v - 0x06F0 + 0x30)!)       // ۰–۹
            default: out.append(u)
            }
        }
        return String(out)
    }

    /// The words of a query, folded, with a leading Arabic "ال" or "وال" dropped from longer words.
    static func tokens(_ query: String) -> [String] {
        fold(query)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { word in
                for prefix in ["وال", "بال", "لل", "ال"] where word.hasPrefix(prefix) && word.count > prefix.count + 2 {
                    return String(word.dropFirst(prefix.count))
                }
                return word
            }
    }

    /// Words that mean the same thing to a worried parent, in both languages.
    /// A query word that matches one of these finds text with any of the others.
    static let synonyms: [[String]] = [
        ["fever", "temperature", "fiebre", "calentura", "febre", "fievre", "fieber", "ates", "ateş", "temp", "feverish", "حراره", "سخونه", "سخن", "حمي", "مسخن"],
        ["teeth", "tooth", "dientes", "diente", "denticion", "dentes", "dente", "denticao", "dents", "dent", "zahne", "zahn", "zahnen", "dis", "disler", "diş", "dişler", "teething", "gum", "سن", "اسنان", "تسنين", "ضرس", "لثه"],
        ["sleep", "nap", "sueno", "dormir", "siesta", "sono", "soneca", "sommeil", "sieste", "schlaf", "schlafen", "uyku", "uyumak", "naps", "night", "bedtime", "نوم", "ينام", "قيلوله", "سهر", "الليل"],
        ["feed", "feeding", "lactancia", "leche", "biberon", "amamantar", "amamentacao", "leite", "mamadeira", "allaitement", "lait", "stillen", "milch", "flasche", "emzirme", "süt", "sut", "biberon", "milk", "breast", "bottle", "formula", "nursing", "رضاعه", "رضعه", "حليب", "ترضع", "يرضع", "رضاعة"],
        ["food", "solids", "comida", "papilla", "alimentacao", "papinha", "nourriture", "repas", "essen", "brei", "beikost", "yemek", "ek gida", "eat", "eating", "puree", "اكل", "طعام", "يأكل", "ياكل", "وجبه"],
        ["poop", "stool", "popo", "caca", "panal", "estrenimiento", "diarrea", "coco", "fralda", "prisao de ventre", "diarreia", "couche", "selles", "constipation", "windel", "stuhl", "verstopfung", "durchfall", "kaka", "bez", "kabizlik", "ishal", "diaper", "nappy", "pee", "constipation", "diarrhea", "براز", "حفاض", "بول", "امساك", "اسهال", "كاكا", "خروج"],
        ["cry", "crying", "llanto", "llora", "colico", "choro", "chora", "colica", "pleurs", "pleure", "coliques", "weinen", "schreien", "koliken", "aglama", "ağlama", "aglıyor", "kolik", "colic", "fussy", "cries", "بكاء", "بكا", "يبكي", "مغص", "نق"],
        ["smile", "smiling", "sonrisa", "sonrie", "risa", "sorriso", "sorri", "risada", "sourire", "rire", "lacheln", "lachen", "gulumseme", "gülümseme", "gulme", "smiles", "laugh", "laughing", "ابتسامه", "يبتسم", "بسمه", "ضحك", "ضحكه", "يضحك"],
        ["walk", "walking", "caminar", "pasos", "andar", "passos", "marcher", "pas", "laufen", "schritte", "yurume", "yürüme", "adim", "adım", "steps", "step", "مشي", "يمشي", "خطوه", "خطوات"],
        ["crawl", "crawling", "gatear", "gatinhar", "ramper", "quatre pattes", "krabbeln", "emekleme", "حبو", "يحبي", "زحف", "يزحف"],
        ["sit", "sitting", "sentarse", "sentado", "sentar", "sentado", "assis", "assoir", "sitzen", "oturma", "oturmak", "sits", "جلوس", "يجلس", "قعود", "يقعد"],
        ["roll", "rolls", "voltearse", "girar", "rolar", "virar", "retourner", "drehen", "umdrehen", "donme", "dönme", "rolling", "تقلب", "يتقلب", "ينقلب", "يقلب"],
        ["stand", "standing", "pararse", "ficar de pe", "debout", "stehen", "ayakta", "وقوف", "يقف", "واقف"],
        ["talk", "talking", "hablar", "palabras", "balbuceo", "falar", "palavras", "parler", "mots", "babillage", "sprechen", "worter", "brabbeln", "konusma", "konuşma", "kelime", "word", "words", "babble", "babbling", "mama", "dada", "speech", "كلام", "كلمه", "يتكلم", "ماما", "بابا", "مناغاه", "يناغي"],
        ["vomit", "vomiting", "vomito", "reflujo", "regurgitar", "vomitar", "golfada", "refluxo", "vomissement", "reflux", "erbrechen", "spucken", "kusma", "reflü", "spit", "reflux", "قيء", "قيئ", "استفراغ", "ترجيع", "ارتجاع", "يستفرغ"],
        ["rash", "skin", "sarpullido", "piel", "eccema", "erupcao", "pele", "assadura", "eruption", "peau", "eczema", "ausschlag", "haut", "ekzem", "pisik", "cilt", "egzama", "eczema", "spots", "acne", "طفح", "بشره", "حبوب", "اكزيما", "جلد"],
        ["breath", "breathing", "breathe", "تنفس", "نفس", "يتنفس"],
        ["cough", "cold", "tos", "resfriado", "estornudo", "tosse", "resfriado", "espirro", "toux", "rhume", "eternuement", "husten", "schnupfen", "niesen", "oksuruk", "öksürük", "nezle", "hapsirma", "sneeze", "sneezing", "congestion", "سعال", "كحه", "زكام", "رشح", "عطس", "عطاس"],
        ["hiccup", "hiccups", "hipo", "soluco", "hoquet", "schluckauf", "hickiri", "hıçkırık", "حازوقه", "فواق", "زغطه"],
        ["head", "soft", "fontanelle", "راس", "يافوخ"],
        ["bath", "bathing", "bano", "banho", "bain", "baden", "banyo", "حمام", "استحمام", "تحميم"],
        ["play", "game", "jugar", "juego", "juguete", "brincar", "brincadeira", "brinquedo", "jouer", "jeu", "jouet", "spielen", "spiel", "spielzeug", "oyun", "oyuncak", "games", "toy", "toys", "لعب", "لعبه", "العاب", "يلعب"],
        ["weight", "length", "peso", "talla", "crecimiento", "altura", "crescimento", "poids", "taille", "croissance", "gewicht", "grosse", "wachstum", "kilo", "boy", "buyume", "büyüme", "height", "growth", "grow", "وزن", "طول", "نمو", "الطول", "الوزن"],
        ["photo", "photos", "foto", "fotos", "imagen", "foto", "bild", "fotograf", "fotoğraf", "resim", "video", "picture", "video", "صوره", "صور", "فيديو"],
        ["first", "firsts", "primera", "primero", "primeira", "primeiro", "premiere", "premier", "erste", "erster", "ersten", "ilk", "اول", "الاوائل", "اوائل"],
        ["eyes", "eye", "عين", "عيون", "عينين"],
        ["hair", "شعر"],
    ].map { $0.map(SearchText.fold) }

    /// A query word plus everything that means the same.
    /// The typed word comes first; it matches anywhere. Synonyms of three letters or fewer
    /// match only whole words, so "pas" (steps) does not find "passes".
    static func expand(_ token: String) -> [String] {
        var out = [token]
        for group in synonyms where group.contains(where: { $0 == token || ($0.count > 3 && token.count > 3 && ($0.hasPrefix(token) || token.hasPrefix($0))) }) {
            for word in group where !out.contains(word) { out.append(word) }
        }
        return out
    }

    static func words(_ folded: String) -> Set<String> {
        Set(folded.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty })
    }

    /// "6 months", "شهر ٦", "٦ شهور", "month 6", "6m": the age in months the parent is asking about.
    static func monthQuery(_ query: String) -> Int? {
        let words = fold(query).components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        let monthWords: Set<String> = ["month", "months", "mo", "mos", "m", "شهر", "شهور", "اشهر", "شهرين", "الشهر",
                                        "mes", "meses", "mois", "monat", "monate", "monaten", "monats", "ay", "aylik", "aylık"].reduce(into: []) { $0.insert(fold($1)) }
        guard let index = words.firstIndex(where: { Int($0) != nil }) else {
            if words.contains("شهرين") { return 2 }
            if ["سنه", "year", "ano", "an", "jahr", "yil", "yıl"].contains(where: words.contains) { return 12 }
            return nil
        }
        let n = Int(words[index])!
        guard (0...36).contains(n) else { return nil }
        let nearby = words[max(0, index - 1)...min(words.count - 1, index + 1)]
        if nearby.contains(where: { monthWords.contains($0) }) { return n }
        if words[index].hasSuffix("m") { return n }
        return nil
    }
}

// MARK: - Results

enum SearchTarget: Identifiable, Hashable {
    case moment(NSManagedObjectID)
    case first(String)
    case article(String)
    case emergency
    case play(String)
    case food(String)

    var id: String {
        switch self {
        case .moment(let id): "moment:" + id.uriRepresentation().absoluteString
        case .first(let id): "first:" + id
        case .article(let id): "guide:" + id
        case .emergency: "emergency"
        case .play(let id): "play:" + id
        case .food(let id): "food:" + id
        }
    }
}

struct SearchResults {
    var moments: [Moment] = []
    var firsts: [ReelItem] = []
    var milestones: [Milestone] = []
    var articles: [NormalArticle] = []
    var play: [PlayActivity] = []
    var foods: [Food] = []
    var danger: LText?
    var month: Int?

    var isEmpty: Bool { moments.isEmpty && firsts.isEmpty && milestones.isEmpty && articles.isEmpty && play.isEmpty && foods.isEmpty }
}

@MainActor
enum SearchEngine {
    static func search(_ query: String, baby: Baby) -> SearchResults {
        var results = SearchResults()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return results }
        results.danger = danger(in: trimmed, baby: baby)

        if let month = SearchText.monthQuery(trimmed) {
            results.month = month
            return byMonth(month, baby: baby, into: results)
        }

        let tokens = SearchText.tokens(trimmed)
        guard !tokens.isEmpty else { return results }
        let expanded = tokens.map(SearchText.expand)

        /// Every query word must be found (or a word meaning the same). Title hits rank above body hits.
        func found(_ options: [String], in text: String, words: Set<String>) -> Bool {
            options.enumerated().contains { i, term in
                i == 0 || term.count > 3 ? text.contains(term) : words.contains(term)
            }
        }

        func score(_ hay: Hay) -> Int? {
            var total = 0
            for options in expanded {
                if found(options, in: hay.title, words: hay.titleWords) { total += 3 }
                else if found(options, in: hay.body, words: hay.bodyWords) { total += 1 }
                else { return nil }
            }
            return total
        }

        func ranked<T>(_ items: [T], _ hays: [Hay], limit: Int) -> [T] {
            zip(items, hays).enumerated()
                .compactMap { entry -> (Int, Int, T)? in score(entry.element.1).map { ($0, entry.offset, entry.element.0) } }
                .sorted { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 < $1.1 }
                .prefix(limit)
                .map { $0.2 }
        }

        // The baby's own entries are few and change; the catalogues are folded once.
        let birth = baby.birth
        let moments = baby.momentList
        results.moments = ranked(moments, moments.map { m in
            Hay(title: [m.note ?? ""], body: [m.date.map { BabyAge.text(birthDate: birth, at: $0) } ?? ""])
        }, limit: 24)
        let reel = FirstsReelData.items(for: baby)
        results.firsts = ranked(reel, reel.map { item in
            Hay(title: [item.first?.title ?? "", item.kind.title.en, item.kind.title.ar], body: [item.first?.note ?? ""])
        }, limit: 12)
        results.milestones = ranked(Milestones.all, Catalog.milestones, limit: 8)
        results.articles = ranked(NormalGuide.articles, Catalog.articles, limit: 10)
        results.play = ranked(Activities.all, Catalog.play, limit: 6)
        results.foods = ranked(FoodCatalog.all, Catalog.foods, limit: 6)
        return results
    }

    /// Searchable text, already folded.
    struct Hay {
        let title: String
        let body: String
        let titleWords: Set<String>
        let bodyWords: Set<String>
        init(title: [String], body: [String]) {
            self.title = SearchText.fold(title.joined(separator: " "))
            self.body = SearchText.fold(body.joined(separator: " "))
            self.titleWords = SearchText.words(self.title)
            self.bodyWords = SearchText.words(self.body)
        }
    }

    private enum Catalog {
        static let milestones = Milestones.all.map { m in
            Hay(title: [m.text.en, m.text.ar], body: [m.area.title.en, m.area.title.ar])
        }
        static let articles = NormalGuide.articles.map { a in
            Hay(title: [a.question.en, a.question.ar, a.topic.title.en, a.topic.title.ar],
                body: [a.answer.en, a.answer.ar] + a.helps.flatMap { [$0.en, $0.ar] } + a.callIf.flatMap { [$0.en, $0.ar] })
        }
        // Names only: a food's text mentions other foods and every milk feed.
        static let foods = FoodCatalog.all.map { f in
            Hay(title: [f.name.en, f.name.ar, f.allergen?.title.en ?? "", f.allergen?.title.ar ?? ""], body: [])
        }
        static let play = Activities.all.map { p in
            Hay(title: [p.title.en, p.title.ar], body: [p.how.en, p.how.ar, p.why.en, p.why.ar])
        }
    }

    /// Everything from one month of the baby's life, plus what is typical then.
    private static func byMonth(_ month: Int, baby: Baby, into results: SearchResults) -> SearchResults {
        var results = results
        let birth = baby.birth
        func monthOf(_ date: Date?) -> Int? { date.map { BabyAge(birthDate: birth, now: $0).months } }
        results.moments = baby.momentList.filter { monthOf($0.date) == month }
        results.firsts = FirstsReelData.items(for: baby).filter { $0.first != nil && monthOf($0.first?.date) == month }
        let checkpoint = Milestones.checkpoints.first { $0 >= max(month, 2) } ?? Milestones.checkpoints.last!
        results.milestones = Milestones.items(at: checkpoint)
        results.articles = Array(NormalGuide.articles.filter { $0.ages.contains(Double(month) + 0.5) }.prefix(8))
        results.play = Activities.all.filter { $0.months == checkpoint }
        return results
    }

    // MARK: Signs that can't wait

    private static let urgent: [(words: [String], sign: Int)] = [
        (["صعوبه تنفس", "صعوبه في التنفس", "ضيق تنفس", "ضيق نفس", "مش قادر يتنفس", "ما بيتنفس", "لا يتنفس", "ما يتنفس", "يختنق", "اختناق", "شرقان",
          "struggling to breathe", "cant breathe", "can't breathe", "not breathing", "trouble breathing", "difficulty breathing", "choking", "stopped breathing",
          "no respira", "le cuesta respirar", "dificultad para respirar", "se ahoga", "nao respira", "falta de ar", "dificuldade para respirar", "engasgado",
          "ne respire pas", "difficulte a respirer", "s etouffe", "atemnot", "atmet nicht", "erstickt", "nefes darligi", "nefes alamiyor", "boguluyor"], 0),
        (["ازرق", "ازرقاق", "زرقه", "شفايفه زرق", "رمادي", "blue lips", "turning blue", "blue face", "grey lips", "gray lips", "labios azules", "labios morados", "labios roxos", "levres bleues", "blaue lippen", "morarmis", "mor dudak"], 1),
        (["لا يستجيب", "ما بيستجيب", "ما يستجيب", "رخو", "رخاوه", "مرخي", "صعب يصحى", "ما بيصحى", "unresponsive", "floppy", "limp", "wont wake", "won't wake", "hard to wake", "no responde", "nao responde", "ne repond pas", "reagiert nicht", "tepki vermiyor", "uyanmiyor"], 2),
        (["تشنج", "تشنجات", "نوبه", "ارتعاش", "seizure", "seizures", "convulsion", "fitting", "convulsiones", "convulsao", "convulsoes", "crise convulsive", "krampfanfall", "fieberkrampf", "nobet", "havale"], 3),
        (["طفح لا يختفي", "بقع لا تختفي", "rash that does not fade", "non blanching", "doesn't fade", "does not fade"], 5),
        (["قيء اخضر", "استفراغ اخضر", "دم في القيء", "دم في البراز", "براز فيه دم", "قيء فيه دم", "green vomit", "blood in vomit", "blood in poop", "bloody stool", "blood in stool", "sangre", "sangue", "du sang", "blut", "kan"], 6),
        (["جفاف", "ما في حفاض مبلل", "لا يبلل", "dehydration", "dehydrated", "no wet diaper", "deshidratacion", "desidratacao", "deshydratation", "dehydriert", "austrocknung", "susuz kalma"], 7),
        (["بطاريه", "ابتلع", "بلع", "مغناطيس", "تسمم", "سم", "swallowed", "button battery", "battery", "magnet", "poison", "poisoning", "pila", "trago", "engoliu", "bateria", "pile", "avale", "batterie", "verschluckt", "giftig", "pil", "yuttu", "zehir"], 8),
    ]

    /// The emergency sign a query points to, if any. A fever in a baby under 3 months always counts.
    static func danger(in query: String, baby: Baby) -> LText? {
        let q = SearchText.fold(query)
        let signs = NormalGuide.emergencySigns
        let words = Set(SearchText.fold(query).components(separatedBy: CharacterSet.alphanumerics.inverted))
        /// Short words count only as whole words ("سم" is not the "سم" inside "ابتسامه").
        func found(_ phrase: String) -> Bool {
            let f = SearchText.fold(phrase)
            return f.contains(" ") || f.count > 3 ? q.contains(f) : words.contains(f)
        }
        for entry in urgent where entry.words.contains(where: found) {
            if entry.sign < signs.count { return signs[entry.sign] }
        }
        let feverWords = SearchText.synonyms[0]
        let tokens = SearchText.tokens(query)
        let mentionsFever = tokens.contains { t in feverWords.contains { $0 == t || (t.count > 3 && $0.hasPrefix(t)) || (t.count > 3 && t.hasPrefix($0)) } }
        if mentionsFever && baby.age.days < 91 && signs.count > 4 { return signs[4] }
        return nil
    }

    /// Questions about a check-up, a fever or a medicine lead to the doctor visit kit.
    static func pointsToVisitKit(_ query: String) -> Bool {
        let words: Set<String> = Set(["doctor", "pediatrician", "paediatrician", "visit", "checkup", "appointment", "vaccine", "vaccines",
                                      "shots", "medicine", "medication", "dose", "paracetamol", "acetaminophen", "tylenol", "ibuprofen",
                                      "calpol", "nurofen", "sick", "ill", "thermometer",
                                      "طبيب", "دكتور", "الدكتور", "زياره", "موعد", "فحص", "تطعيم", "تطعيمات", "دواء", "خافض", "مسكن",
                                      "باراسيتامول", "ايبوبروفين", "مريض", "تعبان", "ميزان"].map(SearchText.fold))
            .union(SearchText.synonyms[0])
        return SearchText.tokens(query).contains { t in words.contains(t) || words.contains { $0.count > 4 && t.count > 4 && ($0.hasPrefix(t) || t.hasPrefix($0)) } }
    }

    // MARK: Before typing

    /// Quick searches that fit this baby's age right now.
    static func suggestions(for baby: Baby) -> [String] {
        let m = baby.age.months
        var out: [String]
        switch m {
        case ..<3: out = [tr("Sleep", "النوم"), tr("Feeding", "الرضاعة"), tr("Colic", "المغص"), tr("Fever", "الحرارة"), tr("Poop", "البراز")]
        case 3..<6: out = [tr("Teething", "التسنين"), tr("Rolling", "يتقلب"), tr("Smile", "ابتسامة"), tr("Sleep", "النوم"), tr("Laugh", "ضحك")]
        case 6..<12: out = [tr("Teething", "التسنين"), tr("Solids", "الأكل"), tr("Crawling", "يحبي"), tr("Sitting", "يجلس"), tr("Sleep", "النوم")]
        default: out = [tr("Walking", "المشي"), tr("Words", "الكلام"), tr("Sleep", "النوم"), tr("Food", "الأكل"), tr("Play", "لعب")]
        }
        out.insert(tr("\(max(m, 1)) months", "شهر \(max(m, 1))"), at: 2)
        return out
    }
}

// MARK: - Recent searches

enum RecentSearches {
    private static let key = "search.recent"

    static var all: [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }

    static func add(_ query: String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count > 1 else { return }
        var list = all.filter { SearchText.fold($0) != SearchText.fold(q) }
        list.insert(q, at: 0)
        UserDefaults.standard.set(Array(list.prefix(6)), forKey: key)
    }

    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}

// MARK: - Spotlight

/// Puts the baby's moments and firsts, and the guide's questions, into iPhone search (on device only),
/// so "first steps" typed on the Home Screen opens that page in BabyMeter.
enum SpotlightIndex {
    private struct Entry: Sendable {
        let id: String
        let domain: String
        let title: String
        let detail: String
        let keywords: [String]
        let photo: Data?
        let date: Date?
    }

    private static let signatureKey = "spotlight.signature"
    @MainActor private static var pending: Task<Void, Never>?

    /// Re-indexes a few seconds after the app settles, and only if something changed.
    @MainActor
    static func update(babies: [Baby]) {
        guard CSSearchableIndex.isIndexingAvailable(), !ScreenshotMode.isActive else { return }
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            reindex(babies: babies)
        }
    }

    @MainActor
    private static func reindex(babies: [Baby]) {
        var entries: [Entry] = []
        for baby in babies {
            let key = baby.uuid?.uuidString ?? baby.cacheKey
            let name = baby.displayName
            for m in baby.momentList {
                guard let uuid = m.uuid?.uuidString else { continue }
                let age = m.date.map { BabyAge.text(birthDate: baby.birth, at: $0) } ?? ""
                let note = (m.note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                entries.append(Entry(id: "moment|\(key)|\(uuid)", domain: "moments",
                                     title: note.isEmpty ? tr("A moment with \(name)", "لحظة مع \(name)") : note,
                                     detail: [name, age].filter { !$0.isEmpty }.joined(separator: " · "),
                                     keywords: [name, tr("moment", "لحظة")], photo: m.photo, date: m.date))
            }
            for item in FirstsReelData.items(for: baby) {
                guard let first = item.first else { continue }
                let age = first.date.map { BabyAge.text(birthDate: baby.birth, at: $0) } ?? ""
                entries.append(Entry(id: "first|\(key)|\(item.id)", domain: "firsts",
                                     title: "\(first.title) · \(name)",
                                     detail: [first.note ?? "", age].filter { !$0.isEmpty }.joined(separator: " · "),
                                     keywords: [name, tr("first", "أول مرة"), item.kind.title.en, item.kind.title.ar],
                                     photo: first.photo, date: first.date))
            }
        }
        for a in NormalGuide.articles {
            entries.append(Entry(id: "guide||\(a.id)", domain: "guide", title: a.question.text, detail: a.answer.text,
                                 keywords: [a.topic.title.en, a.topic.title.ar, "BabyMeter"], photo: nil, date: nil))
        }
        // Same moments, firsts, notes and language as last time: nothing to do.
        // (Swift's Hasher is seeded per launch, so a stable digest is used instead.)
        var digest = SHA256()
        digest.update(data: Data((L10n.isArabic ? "ar" : "en").utf8))
        for e in entries {
            digest.update(data: Data("\(e.id)|\(e.title)|\(e.detail)|\(e.photo?.count ?? 0)\n".utf8))
        }
        let signature = digest.finalize().map { String(format: "%02x", $0) }.joined()
        guard UserDefaults.standard.string(forKey: signatureKey) != signature else { return }
        UserDefaults.standard.set(signature, forKey: signatureKey)

        Task.detached(priority: .background) {
            let items = entries.map { e -> CSSearchableItem in
                let attributes = CSSearchableItemAttributeSet(contentType: .content)
                attributes.title = e.title
                attributes.contentDescription = e.detail
                attributes.keywords = e.keywords
                attributes.contentCreationDate = e.date
                if let photo = e.photo { attributes.thumbnailData = thumbnail(photo) }
                return CSSearchableItem(uniqueIdentifier: e.id, domainIdentifier: e.domain, attributeSet: attributes)
            }
            let index = CSSearchableIndex.default()
            try? await index.deleteAllSearchableItems()
            try? await index.indexSearchableItems(items)
        }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: signatureKey)
        CSSearchableIndex.default().deleteAllSearchableItems(completionHandler: nil)
    }

    nonisolated private static func thumbnail(_ data: Data) -> Data? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options) else { return nil }
        let thumbOptions = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceThumbnailMaxPixelSize: 240] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions) else { return nil }
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.7)
    }

    /// "moment|<baby>|<uuid>" → the baby's key and what to open.
    @MainActor
    static func target(for identifier: String, babies: [Baby]) -> (baby: Baby?, target: SearchTarget)? {
        let parts = identifier.components(separatedBy: "|")
        guard parts.count == 3 else { return nil }
        let baby = babies.first { ($0.uuid?.uuidString ?? $0.cacheKey) == parts[1] }
        switch parts[0] {
        case "moment":
            guard let baby, let m = baby.momentList.first(where: { $0.uuid?.uuidString == parts[2] }) else { return nil }
            return (baby, .moment(m.objectID))
        case "first": return baby.map { ($0, .first(parts[2])) }
        case "guide": return (nil, .article(parts[2]))
        default: return nil
        }
    }
}
