import Foundation

/// A different short note every day, matched to the baby's age. Practical, calm and
/// consistent with AAP / WHO guidance.
struct DailyTip {
    let months: ClosedRange<Double>
    let icon: BMIcon
    let text: LText
}

enum DailyTips {
    static func tip(for age: BabyAge) -> DailyTip {
        let m = age.developmentalMonths
        let matching = all.filter { $0.months.contains(m) }
        let pool = matching.isEmpty ? all : matching
        return pool[age.days % pool.count]
    }

    static let all: [DailyTip] = [
        // 0–1 month
        .init(months: 0...1, icon: .sleep, text: LText("Back to sleep, every sleep: on a firm, flat surface with nothing else in the crib.", "النوم على الظهر في كل مرة: على سطح صلب ومستوٍ ولا شيء آخر في السرير.")),
        .init(months: 0...1, icon: .feeding, text: LText("Early hunger signs — rooting, hands to mouth, lip smacking — come before crying. Feeding then is calmer for both of you.", "علامات الجوع المبكرة — البحث بالفم، اليد إلى الفم، تحريك الشفتين — تسبق البكاء. الإرضاع عندها أهدأ لكما.")),
        .init(months: 0...1, icon: .body, text: LText("Skin-to-skin is not only for the hospital. It steadies breathing, warmth and feeding at home too.", "ملامسة الجلد للجلد ليست للمستشفى فقط؛ فهي تنظّم التنفس والدفء والرضاعة في البيت أيضًا.")),
        .init(months: 0...1, icon: .health, text: LText("A thermometer is the one gadget worth having now. Under 3 months, 38°C (100.4°F) or more means call the doctor.", "ميزان الحرارة هو الجهاز الوحيد الذي يستحق الاقتناء الآن. تحت 3 أشهر، 38°م أو أكثر تعني الاتصال بالطبيب.")),
        .init(months: 0...1, icon: .social, text: LText("Accept the help that's offered. A meal or one hour of sleep is a real gift right now.", "اقبل المساعدة المعروضة عليك. وجبة طعام أو ساعة نوم هدية حقيقية الآن.")),
        .init(months: 0...1, icon: .crying, text: LText("Crying is how newborns talk. Check hunger, diaper, temperature, cuddles — and sometimes they just need to cry in your arms.", "البكاء لغة المولود. تحقق من الجوع والحفاض والحرارة والحضن — وأحيانًا يحتاج فقط أن يبكي بين ذراعيك.")),
        .init(months: 0...1, icon: .bath, text: LText("Two or three baths a week are plenty. Clean the folds — neck, armpits, diaper area — the other days.", "حمّامان أو ثلاثة في الأسبوع تكفي. نظّف الثنيات — الرقبة والإبطين ومنطقة الحفاض — في باقي الأيام.")),
        // 1–3 months
        .init(months: 1...3, icon: .smile, text: LText("When your baby smiles, smile back and wait. These little conversations build language long before words.", "عندما يبتسم طفلك، ابتسم له وانتظر. هذه المحادثات الصغيرة تبني اللغة قبل الكلمات بكثير.")),
        .init(months: 1...3, icon: .growth, text: LText("Tummy time adds up: a few minutes after each diaper change counts.", "وقت البطن يتراكم: بضع دقائق بعد كل تغيير حفاض تُحتسب.")),
        .init(months: 1...3, icon: .night, text: LText("Bright, busy days and dark, boring nights help your baby's body clock settle.", "نهار مضيء ونشيط وليل مظلم وهادئ يساعدان ساعة طفلك البيولوجية على الاستقرار.")),
        .init(months: 1...3, icon: .doctor, text: LText("Write questions down as they come. By the checkup, you'll have them all in one place.", "اكتب أسئلتك فور خطورها. عند موعد الفحص ستجدها كلها في مكان واحد.")),
        .init(months: 1...3, icon: .coo, text: LText("Sing the same short song at bedtime every night. Repetition is comforting for babies.", "غنِّ الأغنية القصيرة نفسها كل ليلة قبل النوم. التكرار مطمئن للأطفال.")),
        .init(months: 1...3, icon: .crying, text: LText("If crying feels like too much, it's okay to lay your baby safely in the crib and breathe for five minutes.", "إن أصبح البكاء أكثر من طاقتك، لا بأس أن تضع طفلك بأمان في سريره وتتنفس خمس دقائق.")),
        // 3–6 months
        .init(months: 3...6, icon: .grab, text: LText("Everything goes in the mouth now. Check the floor for anything smaller than a toilet-roll tube.", "كل شيء يذهب إلى الفم الآن. افحص الأرض بحثًا عن أي شيء أصغر من أنبوب ورق الحمام.")),
        .init(months: 3...6, icon: .roll, text: LText("Rolling can start any day. Keep one hand on your baby on changing tables and beds.", "قد يبدأ التقلب في أي يوم. أبقِ يدك على طفلك فوق طاولة التغيير والسرير.")),
        .init(months: 3...6, icon: .laugh, text: LText("Laughter is a skill too. Silly faces and gentle surprises are brain work.", "الضحك مهارة أيضًا. الوجوه المضحكة والمفاجآت اللطيفة تمرين للدماغ.")),
        .init(months: 3...6, icon: .word, text: LText("Read aloud even now. The rhythm of your voice matters more than the story.", "اقرأ بصوت عالٍ حتى الآن. إيقاع صوتك أهم من القصة.")),
        .init(months: 3...6, icon: .food, text: LText("Signs of readiness for solids: sitting with support, good head control, and real interest in your food — usually around 6 months.", "علامات الجاهزية للطعام الصلب: الجلوس بسند، وتحكم جيد بالرأس، واهتمام حقيقي بطعامك — غالبًا حول 6 أشهر.")),
        .init(months: 3...6, icon: .sleep, text: LText("Once your baby shows signs of rolling, it's time to stop swaddling.", "عندما تظهر علامات التقلب على طفلك، حان وقت التوقف عن اللفّ.")),
        // 6–9 months
        .init(months: 6...9, icon: .food, text: LText("Offer iron-rich foods early: meat, beans, lentils, eggs, iron-fortified cereals.", "قدّم أطعمة غنية بالحديد مبكرًا: اللحوم، الفاصولياء، العدس، البيض، الحبوب المدعمة بالحديد.")),
        .init(months: 6...9, icon: .health, text: LText("Choking risks: whole grapes, nuts, popcorn, raw carrot, chunks of meat. Cut, mash or skip them.", "مخاطر الاختناق: العنب الكامل، المكسرات، الفشار، الجزر النيء، قطع اللحم. قطّعها أو اهرسها أو تجنبها.")),
        .init(months: 6...9, icon: .tooth, text: LText("Once a tooth appears, brush twice a day with a rice-grain smear of fluoride toothpaste.", "عند ظهور أول سن، نظّفه مرتين يوميًا بكمية بحجم حبة الأرز من معجون بالفلورايد.")),
        .init(months: 6...9, icon: .social, text: LText("Separation worries are a sign of love. Short, warm goodbyes work better than sneaking out.", "قلق الانفصال علامة حب. الوداع القصير الدافئ أفضل من التسلل خفية.")),
        .init(months: 6...9, icon: .crawl, text: LText("Get down to floor level and look around: that's your baby's world now. Secure what you see.", "انزل إلى مستوى الأرض وانظر حولك: هذا عالم طفلك الآن. أمّن ما تراه.")),
        .init(months: 6...9, icon: .feeding, text: LText("Water in an open cup with meals is good practice from 6 months.", "الماء في كوب مفتوح مع الوجبات تمرين جيد ابتداءً من 6 أشهر.")),
        // 9–12 months
        .init(months: 9...12, icon: .wave, text: LText("Wave, clap and point together. Gestures are the bridge to first words.", "لوّحا وصفّقا وأشيرا معًا. الإشارات جسر الكلمات الأولى.")),
        .init(months: 9...12, icon: .stand, text: LText("Anchor bookcases and dressers to the wall — climbers start early.", "ثبّت رفوف الكتب والخزائن بالجدار — التسلق يبدأ مبكرًا.")),
        .init(months: 9...12, icon: .word, text: LText("Name everything your baby looks at. Understanding comes long before speaking.", "سمِّ كل ما ينظر إليه طفلك. الفهم يسبق الكلام بكثير.")),
        .init(months: 9...12, icon: .food, text: LText("Let your baby feed themselves soft finger foods. Mess is part of learning.", "دع طفلك يطعم نفسه أطعمة طرية بأصابعه. الفوضى جزء من التعلّم.")),
        .init(months: 9...12, icon: .health, text: LText("Button batteries and magnets are emergencies if swallowed. Keep remotes and toys closed tight.", "بطاريات الأزرار والمغناطيس حالة طارئة إن ابتُلعت. أبقِ أجهزة التحكم والألعاب محكمة الإغلاق.")),
        .init(months: 9...12, icon: .birthday, text: LText("Plan the one-year photo now: same spot as the newborn photo makes a beautiful pair.", "خطط لصورة العام الأول الآن: المكان نفسه لصورة الولادة يصنع ثنائيًا جميلًا.")),
        // 12–24 months
        .init(months: 12...24, icon: .word, text: LText("Expand their words: they say \"ball\", you say \"Big red ball!\"", "وسّع كلماته: يقول «كرة» فتقول «كرة حمراء كبيرة!»")),
        .init(months: 12...24, icon: .crying, text: LText("In a tantrum, stay close and calm. Name the feeling; the lesson can wait until it passes.", "أثناء نوبة الغضب ابقَ قريبًا وهادئًا. سمِّ الشعور، والدرس يمكن أن ينتظر.")),
        .init(months: 12...24, icon: .food, text: LText("Toddlers eat a lot one day and little the next. Look at the week, not the meal.", "يأكل الطفل كثيرًا يومًا وقليلًا في اليوم التالي. انظر إلى الأسبوع لا إلى الوجبة.")),
        .init(months: 12...24, icon: .development, text: LText("Choose toys that do less, so your child does more: blocks, balls, cups, books.", "اختر ألعابًا تفعل أقل ليفعل طفلك أكثر: مكعبات، كرات، أكواب، كتب.")),
        .init(months: 12...24, icon: .outing, text: LText("Time outdoors every day helps sleep, mood and movement.", "الوقت في الخارج يوميًا يحسّن النوم والمزاج والحركة.")),
        .init(months: 12...24, icon: .sleep, text: LText("A predictable bedtime routine — bath, book, song, bed — makes nights easier.", "روتين نوم ثابت — حمّام، كتاب، أغنية، سرير — يجعل الليالي أسهل.")),
        // 24–36 months
        .init(months: 24...36, icon: .thinking, text: LText("Answer \"why?\" with curiosity: \"What do you think?\" grows thinking.", "أجب عن «ليش؟» بفضول: «شو رأيك أنت؟» ينمّي التفكير.")),
        .init(months: 24...36, icon: .social, text: LText("Playdates teach sharing slowly. Taking turns is a skill still under construction.", "اللقاءات مع الأطفال تعلّم المشاركة ببطء. تبادل الأدوار مهارة لا تزال قيد البناء.")),
        .init(months: 24...36, icon: .diapers, text: LText("Potty readiness: staying dry for 2 hours, telling you about a wet diaper, interest in the toilet.", "علامات الجاهزية للنونية: البقاء جافًا ساعتين، إخبارك بالحفاض المبلل، الاهتمام بالمرحاض.")),
        .init(months: 24...36, icon: .word, text: LText("Read the same favourite book again — repetition builds vocabulary.", "اقرأ الكتاب المفضل مرة أخرى — التكرار يبني المفردات.")),
        // Any age
        .init(months: 0...36, icon: .social, text: LText("You don't need to be perfect. Babies thrive with parents who notice, repair and try again.", "لست بحاجة لأن تكون مثاليًا. يزدهر الأطفال مع والدين يلاحظون ويصلحون ويحاولون مجددًا.")),
        .init(months: 0...36, icon: .doctor, text: LText("If something feels wrong, call. Doctors would rather hear from you early.", "إن شعرت أن هناك خطبًا ما فاتصل. الأطباء يفضّلون أن يسمعوا منك مبكرًا.")),
        .init(months: 0...36, icon: .memories, text: LText("Take one ordinary photo today. Ordinary days are the ones you'll miss.", "التقط صورة عادية اليوم. الأيام العادية هي التي ستشتاق إليها.")),
    ]
}
