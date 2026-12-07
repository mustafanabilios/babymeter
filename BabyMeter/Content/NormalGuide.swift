import SwiftUI

// "Is this normal?" — the questions new parents search at 3 a.m., answered calmly.
// Based on AAP (HealthyChildren.org), CDC and WHO guidance. Safety information
// ("Call your doctor if…" and the emergency signs) is free for everyone, always.

enum GuideTopic: String, CaseIterable, Identifiable {
    case breathing, sleep, feeding, diapers, crying, skin, body, development, health
    var id: String { rawValue }

    var title: LText {
        switch self {
        case .breathing: LText("Breathing & sounds", "التنفس والأصوات")
        case .sleep: LText("Sleep", "النوم")
        case .feeding: LText("Feeding", "الرضاعة والأكل")
        case .diapers: LText("Poop & pee", "البراز والبول")
        case .crying: LText("Crying & moods", "البكاء والمزاج")
        case .skin: LText("Skin", "البشرة")
        case .body: LText("Body & head", "الجسم والرأس")
        case .development: LText("Development", "النمو والتطور")
        case .health: LText("Fever & illness", "الحرارة والمرض")
        }
    }

    var symbol: String {
        switch self {
        case .breathing: "wind"
        case .sleep: "moon.stars"
        case .feeding: "drop"
        case .diapers: "circle.dotted"
        case .crying: "speaker.wave.2"
        case .skin: "hand.raised"
        case .body: "figure.child"
        case .development: "chart.line.uptrend.xyaxis"
        case .health: "thermometer.medium"
        }
    }
}

enum Verdict {
    case usuallyNormal, depends, callDoctor

    var label: LText {
        switch self {
        case .usuallyNormal: LText("Usually normal", "طبيعي غالبًا")
        case .depends: LText("Depends — read the signs", "يعتمد على العلامات")
        case .callDoctor: LText("Call your doctor", "اتصل بالطبيب")
        }
    }

    var tint: Color {
        switch self {
        case .usuallyNormal: Palette.sage
        case .depends: Palette.butter
        case .callDoctor: Palette.alert
        }
    }

    var symbol: String {
        switch self {
        case .usuallyNormal: "checkmark.circle.fill"
        case .depends: "exclamationmark.circle.fill"
        case .callDoctor: "phone.circle.fill"
        }
    }
}

struct NormalArticle: Identifiable, Hashable {
    let id: String
    let topic: GuideTopic
    let ages: ClosedRange<Double>   // months
    let question: LText
    let verdict: Verdict
    let answer: LText
    let helps: [LText]
    let callIf: [LText]
    /// Free articles show everything; the rest show the verdict and safety signs for free.
    let isFree: Bool
}

enum NormalGuide {
    static func relevant(to months: Double, limit: Int = 4) -> [NormalArticle] {
        let matches = articles.filter { $0.ages.contains(months) }
        // Prefer age-specific topics over all-ages ones.
        return Array(matches.sorted { ($0.ages.upperBound - $0.ages.lowerBound) < ($1.ages.upperBound - $1.ages.lowerBound) }.prefix(limit))
    }

    static func search(_ query: String) -> [NormalArticle] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return articles }
        return articles.filter {
            [$0.question.en, $0.question.ar, $0.answer.en, $0.answer.ar, $0.topic.title.en, $0.topic.title.ar]
                .contains { $0.lowercased().contains(q) }
        }
    }

    static func article(id: String) -> NormalArticle? { articles.first { $0.id == id } }

    // MARK: Emergency signs — always free

    static let emergencySigns: [LText] = [
        LText("Struggling to breathe: very fast breathing, ribs pulling in, grunting with every breath, or pauses longer than 20 seconds", "صعوبة في التنفس: تنفس سريع جدًا، انسحاب الأضلاع للداخل، همهمة مع كل نفس، أو توقف أطول من 20 ثانية"),
        LText("Blue or grey lips, tongue or face", "ازرقاق أو شحوب رمادي في الشفتين أو اللسان أو الوجه"),
        LText("Floppy, unresponsive, or very hard to wake", "رخاوة، عدم استجابة، أو صعوبة شديدة في الإيقاظ"),
        LText("A seizure — stiffening or rhythmic jerking", "نوبة تشنج — تيبّس أو ارتعاش متكرر"),
        LText("Fever of 38°C (100.4°F) or higher in a baby under 3 months", "حرارة 38°م أو أكثر لدى رضيع عمره أقل من 3 أشهر"),
        LText("A rash that does not fade when you press a glass against it", "طفح جلدي لا يختفي عند الضغط عليه بكوب زجاجي"),
        LText("Green vomit, or vomit or poop with blood", "قيء أخضر، أو قيء أو براز فيه دم"),
        LText("Signs of dehydration: no wet diaper for 6–8 hours, dry mouth, sunken soft spot", "علامات الجفاف: لا حفاض مبلل خلال 6–8 ساعات، فم جاف، يافوخ غائر"),
        LText("Swallowed a button battery, magnet or something poisonous", "ابتلع بطارية زر أو مغناطيسًا أو مادة سامة"),
    ]

    // MARK: Articles

    static let articles: [NormalArticle] = baseArticles + moreArticles

    static let baseArticles: [NormalArticle] = [
        NormalArticle(id: "sneezing", topic: .breathing, ages: 0...3,
            question: LText("My newborn sneezes a lot. Is it a cold?", "طفلي المولود يعطس كثيرًا، هل هو زكام؟"),
            verdict: .usuallyNormal,
            answer: LText("Newborns sneeze to clear milk, dust and fluid from their tiny noses. Frequent sneezing without fever is a reflex, not an illness.", "يعطس المولود لتنظيف أنفه الصغير من الحليب والغبار والسوائل. العطاس المتكرر دون حرارة منعكس طبيعي وليس مرضًا."),
            helps: [LText("Saline drops and gentle suction if the nose sounds blocked before feeds", "قطرات محلول ملحي وشفط لطيف إن بدا الأنف مسدودًا قبل الرضعة"), LText("Keep the room smoke-free", "أبقِ الغرفة خالية من الدخان")],
            callIf: [LText("Fever of 38°C (100.4°F) or more", "حرارة 38°م أو أكثر"), LText("Breathing looks hard or fast", "التنفس يبدو صعبًا أو سريعًا"), LText("Thick discharge with poor feeding", "إفرازات كثيفة مع ضعف في الرضاعة")],
            isFree: true),
        NormalArticle(id: "hiccups", topic: .breathing, ages: 0...12,
            question: LText("Why does my baby get hiccups so often?", "لماذا تصيب الحازوقة طفلي كثيرًا؟"),
            verdict: .usuallyNormal,
            answer: LText("Hiccups are common in babies, often after feeds, and they rarely bother them. They usually stop on their own within minutes.", "الحازوقة شائعة لدى الأطفال خاصة بعد الرضاعة، ونادرًا ما تزعجهم، وتتوقف عادةً وحدها خلال دقائق."),
            helps: [LText("Burp during and after feeds", "التجشئة أثناء الرضاعة وبعدها"), LText("Feed before your baby is frantically hungry", "أرضعه قبل أن يشتد جوعه")],
            callIf: [LText("Hiccups come with frequent vomiting or distress during feeds", "الحازوقة مع قيء متكرر أو ضيق أثناء الرضاعة"), LText("They seem to disturb sleep or feeding every day", "تُزعج نومه أو رضاعته كل يوم")],
            isFree: true),
        NormalArticle(id: "periodic-breathing", topic: .breathing, ages: 0...3,
            question: LText("My baby's breathing is irregular when asleep", "تنفس طفلي غير منتظم أثناء النوم"),
            verdict: .depends,
            answer: LText("Newborns often breathe fast, then slow, with short pauses of 5–10 seconds — called periodic breathing. It is normal and fades over the first months.", "يتنفس المولود غالبًا بسرعة ثم ببطء مع توقفات قصيرة من 5 إلى 10 ثوانٍ، ويُسمى التنفس الدوري. وهو طبيعي ويختفي خلال الأشهر الأولى."),
            helps: [LText("Always place your baby on their back to sleep, on a firm flat surface", "ضع طفلك دائمًا على ظهره للنوم على سطح مستوٍ وصلب"), LText("Watch the colour: pink lips are reassuring", "راقب اللون: الشفاه الوردية مطمئنة")],
            callIf: [LText("Pauses longer than 20 seconds", "توقف أطول من 20 ثانية"), LText("Blue or grey colour around the lips", "ازرقاق أو شحوب حول الشفتين"), LText("Ribs pulling in, flaring nostrils or grunting with every breath", "انسحاب الأضلاع أو اتساع فتحتي الأنف أو همهمة مع كل نفس"), LText("More than 60 breaths a minute while calm", "أكثر من 60 نفسًا في الدقيقة وهو هادئ")],
            isFree: true),
        NormalArticle(id: "grunting", topic: .breathing, ages: 0...3,
            question: LText("My baby grunts and strains in their sleep", "طفلي يهمهم ويشدّ أثناء نومه"),
            verdict: .usuallyNormal,
            answer: LText("Newborns are noisy sleepers. Grunts, squeaks and straining are part of learning to move gas and poop and of light, active sleep.", "المواليد كثيرو الأصوات أثناء النوم. الهمهمة والصرير والشدّ جزء من تعلم إخراج الغازات والبراز ومن النوم الخفيف النشط."),
            helps: [LText("Bicycle the legs gently while awake", "حرّك ساقيه كالدراجة بلطف وهو مستيقظ"), LText("Tummy time helps move gas", "وقت البطن يساعد على إخراج الغازات")],
            callIf: [LText("Grunting with every single breath", "همهمة مع كل نفس"), LText("Grunting with fever, poor feeding or unusual sleepiness", "همهمة مع حرارة أو ضعف رضاعة أو نعاس غير عادي")],
            isFree: false),
        NormalArticle(id: "startle", topic: .development, ages: 0...5,
            question: LText("My baby suddenly jerks and throws their arms out", "طفلي ينتفض فجأة ويفرد ذراعيه"),
            verdict: .usuallyNormal,
            answer: LText("This is the Moro (startle) reflex, a healthy sign of a developing nervous system. It fades by about 4–6 months.", "هذا منعكس مورو (الإجفال)، وهو علامة صحية على نمو الجهاز العصبي، ويختفي عادةً بين 4 و6 أشهر."),
            helps: [LText("A snug swaddle can calm startles in the early weeks — stop once your baby tries to roll", "اللفّ المريح يهدئ الانتفاضات في الأسابيع الأولى — توقّف عنه عندما يحاول التقلّب")],
            callIf: [LText("Rhythmic jerking that doesn't stop when you hold the limb", "ارتعاش متكرر لا يتوقف عند إمساك الطرف"), LText("Stiffening with eyes rolling or staring", "تيبّس مع انقلاب العينين أو التحديق"), LText("The startle only happens on one side", "الانتفاض يحدث في جهة واحدة فقط")],
            isFree: true),
        NormalArticle(id: "spit-up", topic: .feeding, ages: 0...12,
            question: LText("My baby spits up after almost every feed", "طفلي يرجّع بعد كل رضعة تقريبًا"),
            verdict: .depends,
            answer: LText("Spitting up is very common because the valve at the top of the stomach is still immature. A content baby who gains weight is a \"happy spitter\". It usually improves by 12 months.", "الترجيع شائع جدًا لأن الصمام أعلى المعدة لم ينضج بعد. الطفل المرتاح الذي يزداد وزنه يُسمى «مرجّع سعيد»، ويتحسن الأمر عادةً بحلول 12 شهرًا."),
            helps: [LText("Smaller, more frequent feeds", "رضعات أصغر وأكثر تكرارًا"), LText("Keep your baby upright for 20–30 minutes after feeding", "أبقِه منتصبًا 20–30 دقيقة بعد الرضاعة"), LText("Burp mid-feed", "التجشئة في منتصف الرضعة")],
            callIf: [LText("Forceful, projectile vomiting — especially at 2–8 weeks", "قيء قوي مندفع — خاصة بين الأسبوع 2 و8"), LText("Green or bloody vomit", "قيء أخضر أو فيه دم"), LText("Poor weight gain or refusing feeds", "ضعف زيادة الوزن أو رفض الرضاعة"), LText("Fewer wet diapers", "حفاضات مبللة أقل")],
            isFree: true),
        NormalArticle(id: "cluster-feeding", topic: .feeding, ages: 0...4,
            question: LText("My baby wants to feed every hour in the evening", "طفلي يريد الرضاعة كل ساعة في المساء"),
            verdict: .usuallyNormal,
            answer: LText("Cluster feeding is normal in the early weeks and during growth spurts. It builds milk supply and often comes before a longer sleep.", "الرضاعة العنقودية طبيعية في الأسابيع الأولى وأثناء طفرات النمو. تزيد إدرار الحليب وغالبًا تسبق نومًا أطول."),
            helps: [LText("Set up a comfy spot with water and snacks", "جهّز مكانًا مريحًا مع ماء ووجبة خفيفة"), LText("Share the load: your partner can handle burping and settling", "تقاسما المهمة: يمكن للشريك التجشئة والتهدئة")],
            callIf: [LText("Fewer than 6 wet diapers a day after day 5", "أقل من 6 حفاضات مبللة يوميًا بعد اليوم الخامس"), LText("Not back to birth weight by 2 weeks", "لم يستعد وزن الولادة بعد أسبوعين"), LText("Feeds are painful for you", "الرضاعة مؤلمة لك")],
            isFree: true),
        NormalArticle(id: "enough-milk", topic: .feeding, ages: 0...6,
            question: LText("How do I know my baby is getting enough milk?", "كيف أعرف أن طفلي يحصل على حليب كافٍ؟"),
            verdict: .depends,
            answer: LText("The best signs are diapers and weight: at least 6 wet diapers a day after day 5, regaining birth weight by 10–14 days, then steady gain along a growth curve.", "أفضل العلامات هي الحفاضات والوزن: 6 حفاضات مبللة يوميًا على الأقل بعد اليوم الخامس، واستعادة وزن الولادة خلال 10–14 يومًا، ثم زيادة ثابتة على منحنى النمو."),
            helps: [LText("Log weights in BabyMeter to see the percentile curve", "سجّل الأوزان لترى منحنى المئين"), LText("Feed on demand, about 8–12 times a day in the early weeks", "أرضعه حسب الطلب، نحو 8–12 مرة يوميًا في الأسابيع الأولى")],
            callIf: [LText("Fewer than 4 wet diapers in 24 hours", "أقل من 4 حفاضات مبللة في 24 ساعة"), LText("Dark urine or orange crystals after day 4", "بول داكن أو بلورات برتقالية بعد اليوم الرابع"), LText("Very sleepy and hard to wake for feeds", "نعسان جدًا ويصعب إيقاظه للرضاعة"), LText("Weight dropping across percentile lines", "الوزن ينخفض عبر خطوط المئين")],
            isFree: false),
        NormalArticle(id: "poop-color", topic: .diapers, ages: 0...12,
            question: LText("Is green poop normal?", "هل البراز الأخضر طبيعي؟"),
            verdict: .usuallyNormal,
            answer: LText("Yellow, green, tan and brown are all normal baby poop colours. Breastfed poop is often mustard-yellow and seedy.", "الأصفر والأخضر والبيج والبني كلها ألوان طبيعية لبراز الرضيع. براز الرضاعة الطبيعية غالبًا أصفر خردلي ومحبّب."),
            helps: [LText("Colour changes with diet are expected", "تغيّر اللون مع الغذاء متوقع")],
            callIf: [LText("White, pale grey or chalky poop — call the same day", "براز أبيض أو رمادي باهت أو طباشيري — اتصل في اليوم نفسه"), LText("Black poop after the first few days", "براز أسود بعد الأيام الأولى"), LText("Red streaks or blood", "خطوط حمراء أو دم")],
            isFree: true),
        NormalArticle(id: "no-poop", topic: .diapers, ages: 0...12,
            question: LText("My baby hasn't pooped for days", "طفلي لم يتبرز منذ أيام"),
            verdict: .depends,
            answer: LText("After about 6 weeks, some breastfed babies poop only once every few days — normal if the poop is soft. In the first weeks, though, breastfed babies usually poop several times a day.", "بعد نحو 6 أسابيع، قد يتبرز بعض الرضّع طبيعيًا مرة كل بضعة أيام — طبيعي إن كان البراز طريًا. لكن في الأسابيع الأولى يتبرز الرضيع عادةً عدة مرات يوميًا."),
            helps: [LText("Gentle tummy massage and leg cycling", "تدليك لطيف للبطن وتحريك الساقين"), LText("After 6 months: water and fibre-rich foods", "بعد 6 أشهر: الماء والأطعمة الغنية بالألياف")],
            callIf: [LText("Under 6 weeks and fewer than 3 poops a day", "عمره أقل من 6 أسابيع ويتبرز أقل من 3 مرات يوميًا"), LText("Hard, pebble-like poop or blood", "براز صلب كالحصى أو فيه دم"), LText("Swollen belly, vomiting or refusing feeds", "انتفاخ البطن أو قيء أو رفض الرضاعة")],
            isFree: false),
        NormalArticle(id: "straining", topic: .diapers, ages: 0...6,
            question: LText("My baby turns red and strains before pooping", "طفلي يحمرّ ويشدّ قبل التبرز"),
            verdict: .usuallyNormal,
            answer: LText("Babies are still learning to relax their bottom while pushing. Red-faced straining followed by soft poop is normal and fades over the first months.", "لا يزال الرضيع يتعلم إرخاء عضلات الإخراج أثناء الدفع. الشدّ مع احمرار الوجه ثم براز طري أمر طبيعي ويختفي خلال الأشهر الأولى."),
            helps: [LText("Hold knees gently toward the tummy", "اثنِ ركبتيه برفق نحو بطنه"), LText("Avoid stimulating the bottom routinely", "تجنّب تحفيز فتحة الشرج بشكل متكرر")],
            callIf: [LText("The poop is hard and dry", "البراز صلب وجاف"), LText("Straining comes with vomiting or a swollen belly", "الشدّ مع قيء أو انتفاخ في البطن")],
            isFree: false),
        NormalArticle(id: "jaundice", topic: .skin, ages: 0...1,
            question: LText("My baby's skin or eyes look yellow", "بشرة طفلي أو عيناه تبدوان صفراوين"),
            verdict: .depends,
            answer: LText("Mild jaundice is common between days 2 and 5 and usually clears in 1–2 weeks. Because high levels can be harmful, every yellow newborn should be checked by a doctor or nurse.", "اليرقان الخفيف شائع بين اليوم الثاني والخامس ويزول عادةً خلال أسبوع أو أسبوعين. ولأن المستويات المرتفعة قد تكون ضارة، يجب أن يفحص الطبيب أو الممرض كل مولود يبدو أصفر."),
            helps: [LText("Frequent feeding helps clear jaundice", "الرضاعة المتكررة تساعد على التخلص من اليرقان"), LText("Check colour by pressing gently on the nose or chest in daylight", "افحص اللون بالضغط برفق على الأنف أو الصدر في ضوء النهار")],
            callIf: [LText("Yellow in the first 24 hours — urgent", "اصفرار في أول 24 ساعة — عاجل"), LText("Yellow spreading to the belly, arms or legs", "اصفرار يمتد إلى البطن أو الذراعين أو الساقين"), LText("Very sleepy or feeding poorly", "نعسان جدًا أو يرضع بضعف"), LText("Lasting beyond 2 weeks, or pale poop and dark urine", "يستمر أكثر من أسبوعين، أو براز باهت وبول داكن")],
            isFree: true),
        NormalArticle(id: "baby-acne", topic: .skin, ages: 0...3,
            question: LText("Little spots and pimples on my baby's face", "حبوب وبقع صغيرة على وجه طفلي"),
            verdict: .usuallyNormal,
            answer: LText("Newborn acne, milia (tiny white dots) and blotchy red patches are very common in the first weeks and clear on their own.", "حب شباب المواليد والنقاط البيضاء الصغيرة (الدخينات) والبقع الحمراء شائعة جدًا في الأسابيع الأولى وتزول وحدها."),
            helps: [LText("Wash with plain water and pat dry", "اغسل بالماء فقط وجفّف بالتربيت"), LText("Skip creams and oils on the face", "تجنّب الكريمات والزيوت على الوجه")],
            callIf: [LText("Blisters, pus or crusting", "بثور أو صديد أو قشور"), LText("Spots with a fever", "حبوب مع حرارة"), LText("A rash that doesn't fade under a pressed glass — emergency", "طفح لا يختفي تحت كوب مضغوط — حالة طارئة")],
            isFree: false),
        NormalArticle(id: "cradle-cap", topic: .skin, ages: 0...12,
            question: LText("Yellow, flaky crust on my baby's scalp", "قشور صفراء على فروة رأس طفلي"),
            verdict: .usuallyNormal,
            answer: LText("Cradle cap is harmless and doesn't itch. It usually clears by itself within months.", "قشرة الرأس عند الرضّع غير ضارة ولا تسبب حكة، وتزول عادةً وحدها خلال أشهر."),
            helps: [LText("Rub in a little baby oil, wait 15 minutes, then wash", "ادهن بقليل من زيت الأطفال وانتظر 15 دقيقة ثم اغسل"), LText("Loosen flakes with a soft brush — don't pick", "فكّ القشور بفرشاة ناعمة — لا تقتلعها")],
            callIf: [LText("It spreads to the body or looks red and weepy", "انتشرت إلى الجسم أو بدت حمراء ونازّة"), LText("Your baby seems itchy or uncomfortable", "يبدو طفلك منزعجًا أو يحكّ")],
            isFree: false),
        NormalArticle(id: "cord", topic: .body, ages: 0...1,
            question: LText("How should the umbilical cord stump look?", "كيف يجب أن يبدو بقايا الحبل السري؟"),
            verdict: .usuallyNormal,
            answer: LText("The stump dries, darkens and falls off in 1–3 weeks. A few drops of blood when it comes away are normal.", "يجف البقايا ويغمق ويسقط خلال 1–3 أسابيع. بضع قطرات من الدم عند سقوطه أمر طبيعي."),
            helps: [LText("Keep it clean and dry; fold the diaper below it", "أبقه نظيفًا وجافًا، واطوِ الحفاض أسفله"), LText("Sponge baths until it falls off", "استحمام بالإسفنجة حتى يسقط")],
            callIf: [LText("Redness spreading onto the belly skin", "احمرار يمتد على جلد البطن"), LText("Pus, a bad smell or fever", "صديد أو رائحة كريهة أو حرارة"), LText("Bleeding that doesn't stop with gentle pressure", "نزيف لا يتوقف بالضغط اللطيف")],
            isFree: false),
        NormalArticle(id: "crossed-eyes", topic: .body, ages: 0...6,
            question: LText("My baby's eyes sometimes look crossed", "عينا طفلي تبدوان أحيانًا حولاوين"),
            verdict: .depends,
            answer: LText("Eyes drifting or crossing now and then is normal in the first 3–4 months while eye muscles strengthen.", "انحراف العينين أو تحولهما أحيانًا طبيعي في الأشهر 3–4 الأولى بينما تقوى عضلات العين."),
            helps: [LText("Face-to-face play helps eye coordination", "اللعب وجهًا لوجه يساعد على تناسق العينين")],
            callIf: [LText("An eye that turns constantly, or after 4 months", "عين منحرفة باستمرار، أو بعد عمر 4 أشهر"), LText("A white or yellow glow in the pupil in photos — urgent", "توهج أبيض أو أصفر في البؤبؤ في الصور — عاجل"), LText("Not following faces by 3 months", "لا يتابع الوجوه بعمر 3 أشهر")],
            isFree: false),
        NormalArticle(id: "eye-discharge", topic: .body, ages: 0...12,
            question: LText("Sticky eyes or watery eye", "عين لزجة أو دامعة"),
            verdict: .usuallyNormal,
            answer: LText("A blocked tear duct is common in babies and causes watering and mild crust in a white, quiet eye. Most open by the first birthday.", "انسداد القناة الدمعية شائع لدى الرضّع ويسبب دموعًا وقشورًا خفيفة في عين بيضاء هادئة، ويُفتح معظمها قبل العام الأول."),
            helps: [LText("Wipe from inside to outside with cooled boiled water", "امسح من الداخل للخارج بماء مغلي مبرّد"), LText("Gentle massage beside the nose, as your doctor shows you", "تدليك لطيف بجانب الأنف كما يريك الطبيب")],
            callIf: [LText("The white of the eye turns red", "احمرار بياض العين"), LText("Swollen or red eyelids", "تورم أو احمرار الجفون"), LText("Thick yellow-green discharge with fever", "إفرازات صفراء خضراء كثيفة مع حرارة")],
            isFree: false),
        NormalArticle(id: "soft-spot", topic: .body, ages: 0...18,
            question: LText("Is it safe to touch the soft spot?", "هل لمس اليافوخ آمن؟"),
            verdict: .usuallyNormal,
            answer: LText("Yes. The fontanelle is protected by a tough membrane; gentle touching and washing are safe. It may pulse with the heartbeat. It closes between 9 and 18 months.", "نعم. اليافوخ محمي بغشاء قوي، واللمس والغسل اللطيف آمنان. قد ينبض مع ضربات القلب، ويُغلق بين 9 و18 شهرًا."),
            helps: [LText("Wash the scalp normally", "اغسل فروة الرأس بشكل عادي")],
            callIf: [LText("Bulging while calm and upright — urgent", "انتفاخ وهو هادئ ومنتصب — عاجل"), LText("Sunken, with fewer wet diapers", "غائر مع قلة الحفاضات المبللة")],
            isFree: false),
        NormalArticle(id: "flat-head", topic: .body, ages: 0...12,
            question: LText("My baby's head has a flat spot", "رأس طفلي فيه جزء مسطّح"),
            verdict: .depends,
            answer: LText("Flat spots are common because babies sleep on their backs — which is still the safest way. Most improve as babies spend more time upright and moving.", "المناطق المسطحة شائعة لأن الأطفال ينامون على ظهورهم — وهي تبقى الطريقة الأكثر أمانًا. يتحسن معظمها مع قضاء وقت أطول منتصبًا ومتحركًا."),
            helps: [LText("Plenty of supervised tummy time", "الكثير من وقت البطن تحت المراقبة"), LText("Alternate which end of the crib their head faces", "بدّل جهة الرأس في السرير"), LText("Less time in car seats and bouncers", "وقت أقل في كرسي السيارة والهزّاز")],
            callIf: [LText("The flat spot is getting worse after 4 months", "تزداد المنطقة تسطحًا بعد 4 أشهر"), LText("Your baby always turns the head to one side", "يدير رأسه دائمًا لجهة واحدة"), LText("A ridge along the skull", "بروز على طول الجمجمة")],
            isFree: false),
        NormalArticle(id: "crying", topic: .crying, ages: 0...4,
            question: LText("My baby cries for hours. Is something wrong?", "طفلي يبكي لساعات، هل هناك خطب ما؟"),
            verdict: .depends,
            answer: LText("Healthy babies can cry 2–3 hours a day, peaking around 6 weeks. Colic means crying more than 3 hours a day, 3 days a week, in a baby who is otherwise well — it passes by 3–4 months.", "قد يبكي الطفل السليم 2–3 ساعات يوميًا، وتبلغ الذروة حول الأسبوع السادس. المغص يعني بكاء أكثر من 3 ساعات يوميًا لثلاثة أيام أسبوعيًا لدى طفل سليم عدا ذلك — ويزول بحلول 3–4 أشهر."),
            helps: [LText("Hold close, shush, sway slowly, let them suck", "احمله قريبًا، همس «ششش»، هزّ ببطء، دعه يمصّ"), LText("A warm bath or a walk outside", "حمام دافئ أو نزهة في الخارج"), LText("Take turns — and take breaks", "تناوبا وخذا استراحات")],
            callIf: [LText("A high-pitched, weak or unusual cry", "بكاء حاد الصوت أو ضعيف أو غير معتاد"), LText("Crying with fever, vomiting or poor feeding", "بكاء مع حرارة أو قيء أو ضعف رضاعة"), LText("You feel you might lose control — put your baby down safely and call someone now", "تشعر أنك قد تفقد السيطرة — ضع طفلك بأمان واتصل بأحد فورًا")],
            isFree: true),
        NormalArticle(id: "newborn-sleep", topic: .sleep, ages: 0...3,
            question: LText("How much should my newborn sleep?", "كم يجب أن ينام طفلي المولود؟"),
            verdict: .usuallyNormal,
            answer: LText("Newborns sleep 14–17 hours in 24 hours, in stretches of 1–4 hours, day and night mixed. Long nights come later.", "ينام المولود 14–17 ساعة في اليوم على فترات من ساعة إلى 4 ساعات، والليل والنهار متداخلان. الليالي الطويلة تأتي لاحقًا."),
            helps: [LText("Safe sleep: on the back, in their own flat crib, nothing else in it", "نوم آمن: على الظهر، في سرير مستوٍ خاص به، ولا شيء آخر فيه"), LText("Bright days and dim, quiet nights", "نهار مضيء وليل خافت وهادئ")],
            callIf: [LText("Very hard to wake for feeds", "يصعب إيقاظه جدًا للرضاعة"), LText("Breathing pauses or colour changes in sleep", "توقف التنفس أو تغير اللون أثناء النوم")],
            isFree: true),
        NormalArticle(id: "sleep-regression", topic: .sleep, ages: 3...7,
            question: LText("My baby slept well, now wakes every two hours", "كان طفلي ينام جيدًا، والآن يستيقظ كل ساعتين"),
            verdict: .usuallyNormal,
            answer: LText("Around 4 months, sleep cycles mature and babies wake more between cycles. It is a developmental shift, not a step backwards, and it settles in a few weeks.", "حول 4 أشهر تنضج دورات النوم ويستيقظ الطفل أكثر بين الدورات. إنه تحوّل نمائي وليس تراجعًا، ويستقر خلال بضعة أسابيع."),
            helps: [LText("A short, repeated bedtime routine", "روتين نوم قصير ومتكرر"), LText("Put down drowsy but awake sometimes", "ضعه في السرير ناعسًا لكن مستيقظًا أحيانًا")],
            callIf: [LText("Waking comes with fever, ear pulling or breathing noises", "الاستيقاظ مع حرارة أو شدّ الأذن أو أصوات تنفس"), LText("Loud snoring with pauses", "شخير عالٍ مع توقفات")],
            isFree: false),
        NormalArticle(id: "rolling-sleep", topic: .sleep, ages: 4...12,
            question: LText("My baby rolls onto their tummy in sleep", "طفلي يتقلب على بطنه أثناء النوم"),
            verdict: .usuallyNormal,
            answer: LText("Keep placing your baby on their back. Once they can roll both ways on their own, it is fine to let them stay in the position they choose.", "استمر بوضع طفلك على ظهره. بمجرد أن يتقلب في الاتجاهين وحده، لا بأس أن تتركه في الوضعية التي يختارها."),
            helps: [LText("Stop swaddling once rolling starts", "توقّف عن اللفّ عند بدء التقلّب"), LText("Keep the crib bare — no pillows, bumpers or loose blankets", "أبقِ السرير فارغًا — بلا وسائد أو مصدات أو أغطية سائبة")],
            callIf: [LText("Your baby can't yet roll back and seems stuck", "لا يستطيع التقلب للخلف ويبدو عالقًا")],
            isFree: false),
        NormalArticle(id: "teething", topic: .health, ages: 3...30,
            question: LText("Lots of drool and chewing — is it teething?", "لعاب كثير وعضّ — هل هو التسنين؟"),
            verdict: .usuallyNormal,
            answer: LText("Drooling and chewing start months before teeth appear. Teething can cause fussiness and a slightly raised temperature, but not a true fever or diarrhoea.", "يبدأ سيلان اللعاب والعضّ قبل ظهور الأسنان بأشهر. قد يسبب التسنين انزعاجًا وارتفاعًا طفيفًا في الحرارة، لكنه لا يسبب حمى حقيقية أو إسهالًا."),
            helps: [LText("A chilled (not frozen) teething ring", "عضّاضة مبرّدة (غير مجمّدة)"), LText("Rub the gums with a clean finger", "دلّك اللثة بإصبع نظيف"), LText("Avoid teething gels with benzocaine and amber necklaces", "تجنّب جل التسنين المحتوي على البنزوكايين وقلادات الكهرمان")],
            callIf: [LText("Fever of 38°C (100.4°F) or more — look for another cause", "حرارة 38°م أو أكثر — ابحث عن سبب آخر"), LText("Refusing to drink", "يرفض الشرب")],
            isFree: false),
        NormalArticle(id: "fever", topic: .health, ages: 0...36,
            question: LText("When is a temperature a fever, and when do I call?", "متى تعتبر الحرارة حمّى، ومتى أتصل بالطبيب؟"),
            verdict: .callDoctor,
            answer: LText("A fever is 38°C (100.4°F) or higher. Under 3 months, any fever needs a doctor right away. Older babies are judged more by how they look and act than by the number.", "الحمّى هي 38°م أو أكثر. تحت عمر 3 أشهر، أي حمّى تحتاج طبيبًا فورًا. أما الأكبر سنًا فيُقيَّمون بمظهرهم وتصرفهم أكثر من الرقم."),
            helps: [LText("Offer extra feeds and fluids", "قدّم رضعات وسوائل إضافية"), LText("Dress lightly", "ألبسه ملابس خفيفة"), LText("Ask your doctor or pharmacist about the right fever medicine and dose for your baby's age and weight", "اسأل الطبيب أو الصيدلي عن خافض الحرارة والجرعة المناسبة لعمر طفلك ووزنه")],
            callIf: [LText("Under 3 months: 38°C (100.4°F) or more — call now", "أقل من 3 أشهر: 38°م أو أكثر — اتصل الآن"), LText("3–6 months: 38.9°C (102°F) or more, or seems unwell", "3–6 أشهر: 38.9°م أو أكثر، أو يبدو متعبًا"), LText("Any age: fever with rash, stiff neck, trouble breathing or unusual sleepiness", "أي عمر: حمّى مع طفح أو تيبّس الرقبة أو صعوبة تنفس أو نعاس غير عادي"), LText("Fever lasting more than 2–3 days", "حمّى تستمر أكثر من 2–3 أيام")],
            isFree: true),
        NormalArticle(id: "thrush", topic: .health, ages: 0...6,
            question: LText("White patches in my baby's mouth", "بقع بيضاء في فم طفلي"),
            verdict: .depends,
            answer: LText("Milk coating wipes off easily. Thrush — a common yeast infection — looks like white patches that don't wipe away and may make feeding uncomfortable. It is easy to treat.", "طبقة الحليب تُمسح بسهولة. أما السُلاق (فطريات شائعة) فيظهر كبقع بيضاء لا تُمسح وقد يجعل الرضاعة مزعجة، وعلاجه سهل."),
            helps: [LText("Sterilise pacifiers and bottle teats", "عقّم اللهايات وحلمات الرضّاعات"), LText("Check your nipples for pain or redness if breastfeeding", "افحص حلمتيك إن كان هناك ألم أو احمرار أثناء الرضاعة")],
            callIf: [LText("Patches that don't wipe off", "بقع لا تُمسح"), LText("Feeding less because of mouth pain", "يرضع أقل بسبب ألم الفم")],
            isFree: false),
        NormalArticle(id: "hormones", topic: .body, ages: 0...2,
            question: LText("Swollen breasts or a little discharge in my newborn", "تورم الثديين أو إفرازات بسيطة لدى المولود"),
            verdict: .usuallyNormal,
            answer: LText("Mother's hormones can cause small breast swelling in boys and girls, and in girls a little white or bloody vaginal discharge in the first weeks. It settles without treatment.", "قد تسبب هرمونات الأم تورمًا بسيطًا في الثديين لدى الذكور والإناث، وإفرازات مهبلية بيضاء أو دموية قليلة لدى البنات في الأسابيع الأولى، وتزول دون علاج."),
            helps: [LText("Don't squeeze the breast buds", "لا تعصر الثديين")],
            callIf: [LText("Redness, heat or hardness of a breast", "احمرار أو سخونة أو صلابة في الثدي"), LText("Fever", "حرارة")],
            isFree: false),
        NormalArticle(id: "weight-gain", topic: .feeding, ages: 0...12,
            question: LText("Is my baby gaining enough weight?", "هل يكتسب طفلي وزنًا كافيًا؟"),
            verdict: .depends,
            answer: LText("What matters is following a curve, not a single number. Healthy babies can sit on the 5th or the 95th percentile; a steady line is reassuring.", "المهم هو اتباع منحنى ثابت وليس رقمًا واحدًا. قد يكون الطفل السليم على المئين 5 أو 95؛ والخط الثابت مطمئن."),
            helps: [LText("Weigh on the same scale, at similar times", "زِنه على الميزان نفسه وفي أوقات متقاربة"), LText("Log each measurement to see the WHO curve", "سجّل كل قياس لترى منحنى منظمة الصحة العالمية")],
            callIf: [LText("Not back to birth weight by 2 weeks", "لم يستعد وزن الولادة خلال أسبوعين"), LText("Crossing down two major percentile lines", "انخفاض عبر خطّي مئين رئيسيين"), LText("Fewer wet diapers or less interest in feeding", "حفاضات مبللة أقل أو اهتمام أقل بالرضاعة")],
            isFree: false),
        NormalArticle(id: "not-crawling", topic: .development, ages: 6...18,
            question: LText("My baby isn't crawling yet", "طفلي لم يحبُ بعد"),
            verdict: .usuallyNormal,
            answer: LText("Crawling isn't on the milestone checklists because many healthy babies scoot, roll or go straight to walking. What matters is that they're finding ways to move and explore.", "الحبو ليس ضمن قوائم المهارات الأساسية لأن كثيرًا من الأطفال الأصحاء يزحفون أو يتدحرجون أو ينتقلون مباشرة إلى المشي. المهم أنهم يجدون طرقًا للحركة والاستكشاف."),
            helps: [LText("Floor time with toys just out of reach", "وقت على الأرض مع ألعاب أبعد قليلًا من متناوله")],
            callIf: [LText("Not sitting without support by 9 months", "لا يجلس دون سند بعمر 9 أشهر"), LText("Uses only one side of the body", "يستخدم جانبًا واحدًا من جسمه فقط"), LText("Feels very floppy or very stiff", "يبدو رخوًا جدًا أو متيبسًا جدًا"), LText("Loses a skill they used to have", "يفقد مهارة كان يتقنها")],
            isFree: false),
        NormalArticle(id: "not-talking", topic: .development, ages: 9...36,
            question: LText("My child isn't saying words yet", "طفلي لا يقول كلمات بعد"),
            verdict: .depends,
            answer: LText("Children's language grows at different speeds, and understanding comes before speaking. Use the milestone checklist for your child's age: if items are \"not yet\" at the checkpoint, talk to your doctor — early support works best.", "تنمو اللغة بسرعات مختلفة، والفهم يسبق الكلام. استخدم قائمة المهارات لعمر طفلك: إن كانت بعض البنود «ليس بعد» عند موعد الفحص، تحدّث مع الطبيب — الدعم المبكر هو الأنجح."),
            helps: [LText("Talk, read and sing every day", "تحدّث واقرأ وغنِّ كل يوم"), LText("Expand on their words", "وسّع كلماته"), LText("Limit background TV", "قلّل التلفاز في الخلفية")],
            callIf: [LText("Not responding to their name by 9–12 months", "لا يستجيب لاسمه بعمر 9–12 شهرًا"), LText("No pointing or gestures by 15 months", "لا يشير ولا يستخدم إيماءات بعمر 15 شهرًا"), LText("Loses words they used to say", "يفقد كلمات كان يقولها"), LText("Any worry about hearing — a hearing test can be done at any age", "أي قلق حول السمع — يمكن فحص السمع في أي عمر")],
            isFree: false),
        NormalArticle(id: "toe-walking", topic: .development, ages: 10...36,
            question: LText("My toddler walks on tiptoes or has bowed legs", "طفلي يمشي على رؤوس أصابعه أو ساقاه مقوّستان"),
            verdict: .usuallyNormal,
            answer: LText("Bowed legs are normal until about 2 years, and many new walkers try tiptoes. Both usually resolve on their own.", "تقوّس الساقين طبيعي حتى عمر السنتين تقريبًا، وكثير من الأطفال الذين بدؤوا المشي يجرّبون رؤوس الأصابع. وكلاهما يزول عادةً وحده."),
            helps: [LText("Barefoot play on varied surfaces", "اللعب حافيًا على أسطح متنوعة")],
            callIf: [LText("Only ever walks on toes, especially after 2 years", "يمشي دائمًا على رؤوس أصابعه، خاصة بعد عمر السنتين"), LText("Bowing in one leg only or getting worse", "التقوس في ساق واحدة أو يزداد سوءًا"), LText("Limping or stiffness", "عرج أو تيبّس")],
            isFree: false),
        NormalArticle(id: "stranger-anxiety", topic: .crying, ages: 6...24,
            question: LText("My baby cries whenever I leave or sees strangers", "طفلي يبكي كلما غادرت أو رأى غرباء"),
            verdict: .usuallyNormal,
            answer: LText("Separation and stranger anxiety show a strong, healthy bond. They peak between 8 and 18 months and fade gradually.", "قلق الانفصال والخوف من الغرباء دليل على ارتباط قوي وصحي، ويبلغان الذروة بين 8 و18 شهرًا ثم يخفّان تدريجيًا."),
            helps: [LText("Short, warm goodbyes — never sneak away", "وداع قصير ودافئ — لا تتسلل خفية"), LText("Let new people warm up slowly", "دع الغرباء يقتربون منه تدريجيًا")],
            callIf: [LText("Distress that stops daily life for weeks", "ضيق يعطّل الحياة اليومية لأسابيع")],
            isFree: false),
        NormalArticle(id: "tantrums", topic: .crying, ages: 12...36,
            question: LText("My toddler has huge tantrums", "طفلي الصغير لديه نوبات غضب شديدة"),
            verdict: .usuallyNormal,
            answer: LText("Tantrums are normal from about 15 months to 4 years: big feelings, few words and a brain still learning to calm down.", "نوبات الغضب طبيعية من نحو 15 شهرًا حتى 4 سنوات: مشاعر كبيرة، كلمات قليلة، ودماغ لا يزال يتعلم التهدئة."),
            helps: [LText("Stay calm and close; name the feeling", "ابقَ هادئًا وقريبًا وسمِّ الشعور"), LText("Keep routines, food and sleep predictable", "حافظ على انتظام الروتين والطعام والنوم")],
            callIf: [LText("Hurting themselves or others during tantrums", "يؤذي نفسه أو غيره أثناء النوبات"), LText("Many tantrums a day, or lasting over 25 minutes", "نوبات كثيرة يوميًا أو تستمر أكثر من 25 دقيقة"), LText("Losing skills they had", "يفقد مهارات كان يتقنها")],
            isFree: false),
        NormalArticle(id: "picky-eating", topic: .feeding, ages: 12...36,
            question: LText("My toddler barely eats anything", "طفلي الصغير لا يكاد يأكل شيئًا"),
            verdict: .usuallyNormal,
            answer: LText("Growth slows after the first birthday, so appetite drops. Toddlers eat a lot one day and very little the next — it balances out over a week.", "يتباطأ النمو بعد العام الأول فتقل الشهية. يأكل الطفل كثيرًا يومًا وقليلًا جدًا في اليوم التالي، ويتوازن الأمر خلال الأسبوع."),
            helps: [LText("Offer small portions on a regular schedule", "قدّم حصصًا صغيرة بمواعيد منتظمة"), LText("Serve a new food alongside a familiar one", "قدّم طعامًا جديدًا مع طعام مألوف"), LText("Avoid filling up on milk or juice", "تجنّب الإكثار من الحليب أو العصير")],
            callIf: [LText("Weight dropping across percentile lines", "الوزن ينخفض عبر خطوط المئين"), LText("Gagging or choking with most textures", "يتقيأ أو يختنق مع معظم القوامات")],
            isFree: false),
    ]
}
