import Foundation

struct FirstKind: Identifiable, Hashable {
    let id: String
    let title: LText
    let prompt: LText       // asked on Today when the moment is likely near
    let symbol: String
    let typicalMonths: Double
}

/// The pages of the Firsts Book — the moments parents never want to forget.
enum FirstsCatalog {
    static func kind(id: String) -> FirstKind? { all.first { $0.id == id } }

    /// The most likely next first that hasn't been saved yet.
    static func nextPrompt(ageMonths: Double, saved: Set<String>) -> FirstKind? {
        all.filter { !saved.contains($0.id) && $0.typicalMonths <= ageMonths + 1.0 }
            .sorted { abs($0.typicalMonths - ageMonths) < abs($1.typicalMonths - ageMonths) }
            .first
    }

    static let all: [FirstKind] = [
        .init(id: "bath", title: LText("First bath", "أول حمّام"), prompt: LText("Did you capture the first bath?", "هل وثّقت أول حمّام؟"), symbol: "bathtub", typicalMonths: 0),
        .init(id: "outing", title: LText("First outing", "أول خروج"), prompt: LText("Where was the first trip outside?", "أين كانت أول نزهة خارج البيت؟"), symbol: "sun.max", typicalMonths: 0.5),
        .init(id: "smile", title: LText("First smile", "أول ابتسامة"), prompt: LText("Has your baby smiled at you yet?", "هل ابتسم لك طفلك بعد؟"), symbol: "face.smiling", typicalMonths: 1.5),
        .init(id: "coo", title: LText("First coo", "أول مناغاة"), prompt: LText("Heard the first \"ooh\" and \"aah\"?", "هل سمعت أول «أوو» و«آه»؟"), symbol: "music.note", typicalMonths: 2),
        .init(id: "laugh", title: LText("First laugh", "أول ضحكة"), prompt: LText("Was there a first real laugh?", "هل جاءت أول ضحكة حقيقية؟"), symbol: "sparkles", typicalMonths: 3.5),
        .init(id: "grab", title: LText("First grab", "أول إمساك"), prompt: LText("Grabbed a toy on purpose yet?", "هل أمسك لعبة عن قصد؟"), symbol: "hand.raised", typicalMonths: 4),
        .init(id: "roll", title: LText("Rolled over", "أول تقلّب"), prompt: LText("Any rolling over yet?", "هل بدأ يتقلّب؟"), symbol: "arrow.triangle.2.circlepath", typicalMonths: 4.5),
        .init(id: "night", title: LText("Slept through the night", "أول نوم ليلة كاملة"), prompt: LText("A whole night of sleep?", "هل نام ليلة كاملة؟"), symbol: "moon.stars", typicalMonths: 5),
        .init(id: "food", title: LText("First food", "أول طعام"), prompt: LText("What was the first taste of food?", "ما أول طعام تذوّقه؟"), symbol: "fork.knife", typicalMonths: 6),
        .init(id: "sit", title: LText("Sat up alone", "أول جلوس"), prompt: LText("Sitting up all alone?", "هل جلس وحده؟"), symbol: "figure.mind.and.body", typicalMonths: 6.5),
        .init(id: "tooth", title: LText("First tooth", "أول سن"), prompt: LText("Spotted a first tooth?", "هل ظهر أول سن؟"), symbol: "mouth", typicalMonths: 7),
        .init(id: "crawl", title: LText("First crawl", "أول حبو"), prompt: LText("On the move — crawling or scooting?", "هل بدأ يحبو أو يزحف؟"), symbol: "tortoise", typicalMonths: 8),
        .init(id: "stand", title: LText("Stood up", "أول وقوف"), prompt: LText("Pulled up to stand yet?", "هل وقف مستندًا؟"), symbol: "figure.stand", typicalMonths: 9),
        .init(id: "wave", title: LText("First wave", "أول تلويح"), prompt: LText("Waved bye-bye yet?", "هل لوّح «باي باي»؟"), symbol: "hand.wave", typicalMonths: 10),
        .init(id: "clap", title: LText("First clap", "أول تصفيق"), prompt: LText("First clapping hands?", "هل صفّق لأول مرة؟"), symbol: "hands.clap", typicalMonths: 10),
        .init(id: "word", title: LText("First word", "أول كلمة"), prompt: LText("What was the first word?", "ما أول كلمة قالها؟"), symbol: "text.bubble", typicalMonths: 11),
        .init(id: "steps", title: LText("First steps", "أول خطوات"), prompt: LText("First steps on their own?", "هل خطا أولى خطواته وحده؟"), symbol: "figure.walk", typicalMonths: 12),
        .init(id: "birthday", title: LText("First birthday", "أول عيد ميلاد"), prompt: LText("Save the first birthday!", "احفظ أول عيد ميلاد!"), symbol: "birthday.cake", typicalMonths: 12),
        .init(id: "haircut", title: LText("First haircut", "أول قصّة شعر"), prompt: LText("First haircut done?", "هل كانت أول قصّة شعر؟"), symbol: "scissors", typicalMonths: 12),
        .init(id: "eid", title: LText("First Eid or holiday", "أول عيد"), prompt: LText("Celebrate the first holiday together", "احتفلوا بأول عيد معًا"), symbol: "gift", typicalMonths: 1),
    ]
}
