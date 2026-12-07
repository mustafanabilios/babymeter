import SwiftUI

// Milestone checklists follow the CDC / AAP "Learn the Signs. Act Early." update (2022).
// Each item is something at least 3 in 4 children do by that age — so "not yet" at the
// checkpoint is a reason to mention it to the doctor, not a reason to panic.

enum MilestoneArea: String, CaseIterable, Identifiable {
    case social, language, thinking, movement
    var id: String { rawValue }

    var title: LText {
        switch self {
        case .social: LText("Social & feelings", "اجتماعي وعاطفي")
        case .language: LText("Talking & listening", "اللغة والتواصل")
        case .thinking: LText("Learning & thinking", "التعلّم والتفكير")
        case .movement: LText("Moving & body", "الحركة والجسم")
        }
    }

    var symbol: String {
        switch self {
        case .social: "heart"
        case .language: "bubble.left"
        case .thinking: "lightbulb"
        case .movement: "figure.walk"
        }
    }

    var tint: Color {
        switch self {
        case .social: Palette.clay
        case .language: Palette.sky
        case .thinking: Palette.butter
        case .movement: Palette.sage
        }
    }
}

struct Milestone: Identifiable, Hashable {
    let id: String
    let months: Int
    let area: MilestoneArea
    let text: LText
}

struct AgeActivity: Hashable {
    let months: Int
    let title: LText
    let how: LText
}

enum Milestones {
    static let checkpoints = [2, 4, 6, 9, 12, 15, 18, 24, 30, 36]

    static func label(_ months: Int) -> String {
        months < 24 ? Count.months(months) : (months % 12 == 0 ? Count.years(months / 12) : tr("2½ years", "سنتان ونصف"))
    }

    static func items(at checkpoint: Int) -> [Milestone] { all.filter { $0.months == checkpoint } }

    /// The checkpoint a baby is working toward right now.
    static func currentCheckpoint(devMonths: Double) -> Int {
        checkpoints.first { Double($0) >= devMonths - 0.25 } ?? checkpoints.last!
    }

    /// Checkpoints the baby has already passed.
    static func passedCheckpoints(devMonths: Double) -> [Int] {
        checkpoints.filter { Double($0) < devMonths - 0.25 }
    }

    static func milestone(id: String) -> Milestone? { all.first { $0.id == id } }

    static func activities(near devMonths: Double) -> [AgeActivity] {
        let cp = currentCheckpoint(devMonths: devMonths)
        return activities.filter { $0.months == cp }
    }

    static let all: [Milestone] = [
        // 2 months
        .init(id: "m2s1", months: 2, area: .social, text: LText("Calms down when spoken to or picked up", "يهدأ عندما تكلّمه أو تحمله")),
        .init(id: "m2s2", months: 2, area: .social, text: LText("Looks at your face", "ينظر إلى وجهك")),
        .init(id: "m2s3", months: 2, area: .social, text: LText("Seems happy to see you when you walk up", "يبدو سعيدًا عندما تقترب منه")),
        .init(id: "m2s4", months: 2, area: .social, text: LText("Smiles when you talk to or smile at them", "يبتسم عندما تكلّمه أو تبتسم له")),
        .init(id: "m2l1", months: 2, area: .language, text: LText("Makes sounds other than crying", "يُصدر أصواتًا غير البكاء")),
        .init(id: "m2l2", months: 2, area: .language, text: LText("Reacts to loud sounds", "يتفاعل مع الأصوات العالية")),
        .init(id: "m2t1", months: 2, area: .thinking, text: LText("Watches you as you move", "يتابعك بعينيه وأنت تتحرك")),
        .init(id: "m2t2", months: 2, area: .thinking, text: LText("Looks at a toy for several seconds", "ينظر إلى لعبة لعدة ثوانٍ")),
        .init(id: "m2m1", months: 2, area: .movement, text: LText("Holds head up when on tummy", "يرفع رأسه وهو على بطنه")),
        .init(id: "m2m2", months: 2, area: .movement, text: LText("Moves both arms and both legs", "يحرّك ذراعيه وساقيه كلتيهما")),
        .init(id: "m2m3", months: 2, area: .movement, text: LText("Opens hands briefly", "يفتح يديه لفترة قصيرة")),

        // 4 months
        .init(id: "m4s1", months: 4, area: .social, text: LText("Smiles on their own to get your attention", "يبتسم من تلقاء نفسه ليجذب انتباهك")),
        .init(id: "m4s2", months: 4, area: .social, text: LText("Chuckles when you try to make them laugh", "يقهقه عندما تحاول إضحاكه")),
        .init(id: "m4s3", months: 4, area: .social, text: LText("Looks at you, moves or makes sounds to keep your attention", "ينظر إليك أو يتحرك أو يُصدر أصواتًا ليبقيك منتبهًا له")),
        .init(id: "m4l1", months: 4, area: .language, text: LText("Coos — makes sounds like \"oooo\" and \"aahh\"", "يناغي بأصوات مثل «أوو» و«آه»")),
        .init(id: "m4l2", months: 4, area: .language, text: LText("Makes sounds back when you talk", "يرد بأصوات عندما تتحدث إليه")),
        .init(id: "m4l3", months: 4, area: .language, text: LText("Turns head toward the sound of your voice", "يدير رأسه نحو صوتك")),
        .init(id: "m4t1", months: 4, area: .thinking, text: LText("Opens mouth when hungry and sees breast or bottle", "يفتح فمه عند الجوع حين يرى الثدي أو الرضّاعة")),
        .init(id: "m4t2", months: 4, area: .thinking, text: LText("Looks at their hands with interest", "ينظر إلى يديه باهتمام")),
        .init(id: "m4m1", months: 4, area: .movement, text: LText("Holds head steady without support when held", "يثبّت رأسه دون سند عندما تحمله")),
        .init(id: "m4m2", months: 4, area: .movement, text: LText("Holds a toy when you put it in their hand", "يمسك اللعبة عندما تضعها في يده")),
        .init(id: "m4m3", months: 4, area: .movement, text: LText("Swings an arm at toys", "يضرب الألعاب بذراعه")),
        .init(id: "m4m4", months: 4, area: .movement, text: LText("Brings hands to mouth", "يضع يديه في فمه")),
        .init(id: "m4m5", months: 4, area: .movement, text: LText("Pushes up onto elbows on tummy", "يرتكز على مرفقيه وهو على بطنه")),

        // 6 months
        .init(id: "m6s1", months: 6, area: .social, text: LText("Knows familiar people", "يميّز الأشخاص المألوفين")),
        .init(id: "m6s2", months: 6, area: .social, text: LText("Likes to look at themself in a mirror", "يحب النظر إلى نفسه في المرآة")),
        .init(id: "m6s3", months: 6, area: .social, text: LText("Laughs", "يضحك")),
        .init(id: "m6l1", months: 6, area: .language, text: LText("Takes turns making sounds with you", "يتبادل معك إصدار الأصوات")),
        .init(id: "m6l2", months: 6, area: .language, text: LText("Blows \"raspberries\"", "ينفخ بشفتيه مُصدرًا صوت «برر»")),
        .init(id: "m6l3", months: 6, area: .language, text: LText("Makes squealing noises", "يُصدر أصوات صياح فرح")),
        .init(id: "m6t1", months: 6, area: .thinking, text: LText("Puts things in mouth to explore them", "يضع الأشياء في فمه ليستكشفها")),
        .init(id: "m6t2", months: 6, area: .thinking, text: LText("Reaches to grab a toy they want", "يمدّ يده ليمسك اللعبة التي يريدها")),
        .init(id: "m6t3", months: 6, area: .thinking, text: LText("Closes lips to show they don't want more food", "يغلق شفتيه ليُظهر أنه لا يريد المزيد من الطعام")),
        .init(id: "m6m1", months: 6, area: .movement, text: LText("Rolls from tummy to back", "يتقلّب من بطنه إلى ظهره")),
        .init(id: "m6m2", months: 6, area: .movement, text: LText("Pushes up with straight arms on tummy", "يرتفع على ذراعين مستقيمتين وهو على بطنه")),
        .init(id: "m6m3", months: 6, area: .movement, text: LText("Leans on hands to support themself when sitting", "يستند على يديه ليدعم نفسه في الجلوس")),

        // 9 months
        .init(id: "m9s1", months: 9, area: .social, text: LText("Is shy, clingy or fearful around strangers", "يخجل أو يتعلّق بك أو يخاف من الغرباء")),
        .init(id: "m9s2", months: 9, area: .social, text: LText("Shows several facial expressions — happy, sad, angry, surprised", "يُظهر تعابير وجه مختلفة: فرح، حزن، غضب، دهشة")),
        .init(id: "m9s3", months: 9, area: .social, text: LText("Looks when you call their name", "يلتفت عندما تناديه باسمه")),
        .init(id: "m9s4", months: 9, area: .social, text: LText("Reacts when you leave — looks, reaches or cries", "يتفاعل عندما تغادر: ينظر أو يمد يديه أو يبكي")),
        .init(id: "m9s5", months: 9, area: .social, text: LText("Smiles or laughs at peek-a-boo", "يبتسم أو يضحك في لعبة «بيكابو»")),
        .init(id: "m9l1", months: 9, area: .language, text: LText("Makes sounds like \"mamamama\" and \"babababa\"", "يُصدر مقاطع مثل «ماماماما» و«بابابابا»")),
        .init(id: "m9l2", months: 9, area: .language, text: LText("Lifts arms up to be picked up", "يرفع ذراعيه ليُحمل")),
        .init(id: "m9t1", months: 9, area: .thinking, text: LText("Looks for objects dropped out of sight", "يبحث عن الأشياء التي تسقط بعيدًا عن نظره")),
        .init(id: "m9t2", months: 9, area: .thinking, text: LText("Bangs two things together", "يضرب شيئين ببعضهما")),
        .init(id: "m9m1", months: 9, area: .movement, text: LText("Gets to a sitting position by themself", "يجلس وحده دون مساعدة")),
        .init(id: "m9m2", months: 9, area: .movement, text: LText("Moves things from one hand to the other", "ينقل الأشياء من يد إلى أخرى")),
        .init(id: "m9m3", months: 9, area: .movement, text: LText("Uses fingers to \"rake\" food toward themself", "يسحب الطعام نحوه بأصابعه")),
        .init(id: "m9m4", months: 9, area: .movement, text: LText("Sits without support", "يجلس دون سند")),

        // 12 months
        .init(id: "m12s1", months: 12, area: .social, text: LText("Plays games with you, like pat-a-cake", "يلعب معك ألعابًا مثل التصفيق والغناء")),
        .init(id: "m12l1", months: 12, area: .language, text: LText("Waves \"bye-bye\"", "يلوّح «باي باي»")),
        .init(id: "m12l2", months: 12, area: .language, text: LText("Calls a parent \"mama\", \"dada\" or another special name", "ينادي أحد والديه «ماما» أو «بابا» أو باسم خاص")),
        .init(id: "m12l3", months: 12, area: .language, text: LText("Understands \"no\" — pauses or stops", "يفهم كلمة «لا» فيتوقف أو يتمهّل")),
        .init(id: "m12t1", months: 12, area: .thinking, text: LText("Puts something in a container, like a block in a cup", "يضع شيئًا في وعاء، كمكعب في كوب")),
        .init(id: "m12t2", months: 12, area: .thinking, text: LText("Looks for things they saw you hide", "يبحث عن الأشياء التي رآك تخفيها")),
        .init(id: "m12m1", months: 12, area: .movement, text: LText("Pulls up to stand", "يسحب نفسه ليقف")),
        .init(id: "m12m2", months: 12, area: .movement, text: LText("Walks while holding on to furniture", "يمشي مستندًا إلى الأثاث")),
        .init(id: "m12m3", months: 12, area: .movement, text: LText("Drinks from an open cup you hold", "يشرب من كوب مفتوح تمسكه أنت")),
        .init(id: "m12m4", months: 12, area: .movement, text: LText("Picks things up between thumb and pointer finger", "يلتقط الأشياء بين الإبهام والسبّابة")),

        // 15 months
        .init(id: "m15s1", months: 15, area: .social, text: LText("Copies other children while playing", "يقلّد الأطفال الآخرين أثناء اللعب")),
        .init(id: "m15s2", months: 15, area: .social, text: LText("Shows you an object they like", "يريك شيئًا يحبه")),
        .init(id: "m15s3", months: 15, area: .social, text: LText("Claps when excited", "يصفّق عندما يكون متحمسًا")),
        .init(id: "m15s4", months: 15, area: .social, text: LText("Hugs a stuffed toy or doll", "يحضن دمية أو لعبة محشوة")),
        .init(id: "m15s5", months: 15, area: .social, text: LText("Shows affection — hugs, cuddles or kisses you", "يُظهر حبه: يحضنك أو يقبّلك")),
        .init(id: "m15l1", months: 15, area: .language, text: LText("Tries one or two words besides \"mama\" or \"dada\"", "يحاول قول كلمة أو كلمتين غير «ماما» و«بابا»")),
        .init(id: "m15l2", months: 15, area: .language, text: LText("Looks at a familiar object when you name it", "ينظر إلى الشيء المألوف عندما تسمّيه")),
        .init(id: "m15l3", months: 15, area: .language, text: LText("Follows directions given with a gesture and words", "ينفّذ طلبًا مصحوبًا بإشارة وكلام")),
        .init(id: "m15l4", months: 15, area: .language, text: LText("Points to ask for something or get help", "يشير ليطلب شيئًا أو مساعدة")),
        .init(id: "m15t1", months: 15, area: .thinking, text: LText("Tries to use things the right way — phone, cup, book", "يحاول استخدام الأشياء بشكل صحيح: الهاتف، الكوب، الكتاب")),
        .init(id: "m15t2", months: 15, area: .thinking, text: LText("Stacks at least two small objects", "يرصّ قطعتين صغيرتين على الأقل فوق بعضهما")),
        .init(id: "m15m1", months: 15, area: .movement, text: LText("Takes a few steps on their own", "يخطو بضع خطوات وحده")),
        .init(id: "m15m2", months: 15, area: .movement, text: LText("Uses fingers to feed themself some food", "يطعم نفسه بعض الطعام بأصابعه")),

        // 18 months
        .init(id: "m18s1", months: 18, area: .social, text: LText("Moves away from you but checks you're close by", "يبتعد عنك لكنه يتأكد أنك قريب")),
        .init(id: "m18s2", months: 18, area: .social, text: LText("Points to show you something interesting", "يشير ليريك شيئًا مثيرًا")),
        .init(id: "m18s3", months: 18, area: .social, text: LText("Puts hands out for you to wash them", "يمدّ يديه لتغسلهما")),
        .init(id: "m18s4", months: 18, area: .social, text: LText("Looks at a few pages in a book with you", "يتصفّح معك بضع صفحات من كتاب")),
        .init(id: "m18s5", months: 18, area: .social, text: LText("Helps you dress them — pushes arm through a sleeve", "يساعدك في إلباسه: يُدخل ذراعه في الكم")),
        .init(id: "m18l1", months: 18, area: .language, text: LText("Tries to say three or more words besides \"mama\" or \"dada\"", "يحاول قول ثلاث كلمات أو أكثر غير «ماما» و«بابا»")),
        .init(id: "m18l2", months: 18, area: .language, text: LText("Follows one-step directions without gestures", "ينفّذ طلبًا من خطوة واحدة دون إشارة")),
        .init(id: "m18t1", months: 18, area: .thinking, text: LText("Copies you doing chores, like sweeping", "يقلّدك في أعمال البيت كالكنس")),
        .init(id: "m18t2", months: 18, area: .thinking, text: LText("Plays with toys in a simple way, like pushing a car", "يلعب بالألعاب بطريقة بسيطة كدفع سيارة")),
        .init(id: "m18m1", months: 18, area: .movement, text: LText("Walks without holding on", "يمشي دون أن يمسك بشيء")),
        .init(id: "m18m2", months: 18, area: .movement, text: LText("Scribbles", "يخربش بالقلم")),
        .init(id: "m18m3", months: 18, area: .movement, text: LText("Drinks from an open cup, maybe with spills", "يشرب من كوب مفتوح وقد ينسكب قليلًا")),
        .init(id: "m18m4", months: 18, area: .movement, text: LText("Feeds themself with fingers and tries a spoon", "يأكل بأصابعه ويحاول استخدام الملعقة")),
        .init(id: "m18m5", months: 18, area: .movement, text: LText("Climbs on and off a couch or chair", "يصعد إلى الكنبة أو الكرسي وينزل وحده")),

        // 24 months
        .init(id: "m24s1", months: 24, area: .social, text: LText("Notices when others are hurt or upset", "يلاحظ حين يتألم الآخرون أو ينزعجون")),
        .init(id: "m24s2", months: 24, area: .social, text: LText("Looks at your face to see how to react to something new", "ينظر إلى وجهك ليعرف كيف يتصرف في موقف جديد")),
        .init(id: "m24l1", months: 24, area: .language, text: LText("Points to things in a book when asked", "يشير إلى الأشياء في الكتاب عندما تسأله")),
        .init(id: "m24l2", months: 24, area: .language, text: LText("Says at least two words together, like \"more milk\"", "يقول كلمتين معًا على الأقل مثل «حليب أكثر»")),
        .init(id: "m24l3", months: 24, area: .language, text: LText("Points to at least two body parts when asked", "يشير إلى جزأين من جسمه على الأقل عندما تسأله")),
        .init(id: "m24l4", months: 24, area: .language, text: LText("Uses more gestures, like blowing a kiss or nodding", "يستخدم إشارات أكثر كإرسال قبلة أو هزّ الرأس")),
        .init(id: "m24t1", months: 24, area: .thinking, text: LText("Holds something in one hand while using the other", "يمسك شيئًا بيد ويستخدم الأخرى")),
        .init(id: "m24t2", months: 24, area: .thinking, text: LText("Tries switches, knobs or buttons on a toy", "يجرّب المفاتيح والأزرار في الألعاب")),
        .init(id: "m24t3", months: 24, area: .thinking, text: LText("Plays with more than one toy at once", "يلعب بأكثر من لعبة في الوقت نفسه")),
        .init(id: "m24m1", months: 24, area: .movement, text: LText("Kicks a ball", "يركل الكرة")),
        .init(id: "m24m2", months: 24, area: .movement, text: LText("Runs", "يركض")),
        .init(id: "m24m3", months: 24, area: .movement, text: LText("Walks up a few stairs, with or without help", "يصعد بضع درجات بمساعدة أو دونها")),
        .init(id: "m24m4", months: 24, area: .movement, text: LText("Eats with a spoon", "يأكل بالملعقة")),

        // 30 months
        .init(id: "m30s1", months: 30, area: .social, text: LText("Plays next to and sometimes with other children", "يلعب بجانب الأطفال الآخرين وأحيانًا معهم")),
        .init(id: "m30s2", months: 30, area: .social, text: LText("Shows what they can do — \"Look at me!\"", "يريك ما يستطيع فعله: «شوف!»")),
        .init(id: "m30s3", months: 30, area: .social, text: LText("Follows simple routines, like clean-up time", "يتّبع روتينًا بسيطًا كوقت ترتيب الألعاب")),
        .init(id: "m30l1", months: 30, area: .language, text: LText("Says about 50 words", "يقول نحو 50 كلمة")),
        .init(id: "m30l2", months: 30, area: .language, text: LText("Says two or more words with an action word, like \"doggie run\"", "يقول كلمتين أو أكثر مع فعل مثل «الكلب يجري»")),
        .init(id: "m30l3", months: 30, area: .language, text: LText("Names things in a book when you point and ask", "يسمّي الأشياء في الكتاب عندما تشير وتسأل")),
        .init(id: "m30l4", months: 30, area: .language, text: LText("Says words like \"I\", \"me\" or \"we\"", "يستخدم كلمات مثل «أنا» و«نحن»")),
        .init(id: "m30t1", months: 30, area: .thinking, text: LText("Uses things to pretend, like feeding a doll", "يستخدم الأشياء في اللعب التخيلي كإطعام دمية")),
        .init(id: "m30t2", months: 30, area: .thinking, text: LText("Shows simple problem-solving, like using a stool to reach", "يحل مشكلات بسيطة كالوقوف على كرسي صغير ليصل")),
        .init(id: "m30t3", months: 30, area: .thinking, text: LText("Follows two-step instructions", "ينفّذ تعليمات من خطوتين")),
        .init(id: "m30t4", months: 30, area: .thinking, text: LText("Knows at least one color", "يعرف لونًا واحدًا على الأقل")),
        .init(id: "m30m1", months: 30, area: .movement, text: LText("Twists things, like doorknobs or lids", "يدير الأشياء كمقابض الأبواب والأغطية")),
        .init(id: "m30m2", months: 30, area: .movement, text: LText("Takes some clothes off by themself", "يخلع بعض ملابسه وحده")),
        .init(id: "m30m3", months: 30, area: .movement, text: LText("Jumps off the ground with both feet", "يقفز عن الأرض بقدميه معًا")),
        .init(id: "m30m4", months: 30, area: .movement, text: LText("Turns book pages one at a time", "يقلب صفحات الكتاب واحدة تلو الأخرى")),

        // 36 months
        .init(id: "m36s1", months: 36, area: .social, text: LText("Calms down within 10 minutes after you leave", "يهدأ خلال 10 دقائق بعد مغادرتك")),
        .init(id: "m36s2", months: 36, area: .social, text: LText("Notices other children and joins them to play", "يلاحظ الأطفال الآخرين وينضم إليهم في اللعب")),
        .init(id: "m36l1", months: 36, area: .language, text: LText("Has a conversation with at least two back-and-forth exchanges", "يتحاور معك بتبادل كلامي مرتين على الأقل")),
        .init(id: "m36l2", months: 36, area: .language, text: LText("Asks who, what, where or why questions", "يسأل: من؟ ماذا؟ أين؟ لماذا؟")),
        .init(id: "m36l3", months: 36, area: .language, text: LText("Says what is happening in a picture or book", "يصف ما يحدث في صورة أو كتاب")),
        .init(id: "m36l4", months: 36, area: .language, text: LText("Says their first name when asked", "يقول اسمه الأول عندما تسأله")),
        .init(id: "m36l5", months: 36, area: .language, text: LText("Talks well enough for others to understand most of the time", "يتكلّم بوضوح يكفي ليفهمه الآخرون غالبًا")),
        .init(id: "m36t1", months: 36, area: .thinking, text: LText("Draws a circle when shown how", "يرسم دائرة عندما تريه كيف")),
        .init(id: "m36t2", months: 36, area: .thinking, text: LText("Avoids touching hot objects when warned", "يتجنب لمس الأشياء الساخنة عندما تحذّره")),
        .init(id: "m36m1", months: 36, area: .movement, text: LText("Strings items together, like large beads", "يُدخل الخرز الكبير في خيط")),
        .init(id: "m36m2", months: 36, area: .movement, text: LText("Puts on some clothes by themself", "يلبس بعض ملابسه وحده")),
        .init(id: "m36m3", months: 36, area: .movement, text: LText("Uses a fork", "يستخدم الشوكة")),
    ]

    static let activities: [AgeActivity] = [
        .init(months: 2, title: LText("Face-to-face chats", "حديث وجهًا لوجه"), how: LText("Hold your baby about 30 cm from your face and talk softly. Pause and let them \"answer\" with sounds or a smile.", "احمل طفلك على بُعد 30 سم تقريبًا من وجهك وكلّمه بهدوء. توقّف قليلًا ودعه «يرد» بصوت أو ابتسامة.")),
        .init(months: 2, title: LText("Tummy time on your chest", "وقت البطن على صدرك"), how: LText("Lie back and rest your baby tummy-down on your chest for a few minutes. Your face is the best reason to lift their head.", "استلقِ وضع طفلك على بطنه فوق صدرك لبضع دقائق. وجهك هو أجمل دافع ليرفع رأسه.")),
        .init(months: 2, title: LText("Follow the rattle", "تتبّع الخشخيشة"), how: LText("Move a rattle slowly from side to side in front of their eyes and watch them track it.", "حرّك خشخيشة ببطء من جانب إلى آخر أمام عينيه ولاحظ كيف يتابعها.")),
        .init(months: 4, title: LText("Copy their coos", "قلّد مناغاته"), how: LText("When your baby coos, coo back. This back-and-forth is the very first conversation.", "عندما يناغي طفلك، ناغِه بالمثل. هذا التبادل هو أول محادثة حقيقية بينكما.")),
        .init(months: 4, title: LText("Reach and grab", "مدّ اليد والإمساك"), how: LText("Hold a soft toy just within reach during tummy time so they stretch and swipe for it.", "ضع لعبة طرية في متناول يده أثناء وقت البطن ليتمدد ويحاول الإمساك بها.")),
        .init(months: 4, title: LText("Mirror smiles", "ابتسامات المرآة"), how: LText("Show your baby a safe mirror and point to their reflection: \"Who's that?\"", "أرِ طفلك مرآة آمنة وأشر إلى صورته: «مين هذا؟»")),
        .init(months: 6, title: LText("Peek-a-boo", "لعبة الاختباء"), how: LText("Hide your face behind your hands and reappear. Laughter here builds trust that you always come back.", "أخفِ وجهك بيديك ثم أظهره. الضحك هنا يبني ثقته بأنك تعود دائمًا.")),
        .init(months: 6, title: LText("Name what they see", "سمِّ ما يراه"), how: LText("When your baby looks at something, name it: \"Ball. A red ball.\" Short, warm, repeated.", "عندما ينظر طفلك إلى شيء، سمِّه له: «كرة. كرة حمراء». كلمات قصيرة ودافئة ومكررة.")),
        .init(months: 6, title: LText("Supported sitting play", "اللعب جالسًا بسند"), how: LText("Sit them in the gap between your legs with toys in front, so they practise balance safely.", "أجلسه بين ساقيك والألعاب أمامه، ليتدرب على التوازن بأمان.")),
        .init(months: 9, title: LText("Where did it go?", "وين راحت؟"), how: LText("Hide a toy under a blanket while they watch and let them find it.", "أخفِ لعبة تحت غطاء أمام عينيه ودعه يجدها.")),
        .init(months: 9, title: LText("Wave and say bye-bye", "لوّح وقل باي باي"), how: LText("Wave every time someone leaves the room. Babies learn gestures before words.", "لوّح كلما غادر أحد الغرفة. يتعلم الأطفال الإشارات قبل الكلمات.")),
        .init(months: 9, title: LText("Finger foods", "طعام الأصابع"), how: LText("Offer soft, small pieces of safe food so they practise the pincer grasp.", "قدّم قطعًا صغيرة وطرية من طعام آمن ليتدرب على الالتقاط بالإصبعين.")),
        .init(months: 12, title: LText("Read and point", "اقرأ وأشِر"), how: LText("Read a picture book and point: \"Where's the cat?\" Wait for them to point too.", "اقرأ كتاب صور وأشِر: «وين القطة؟» وانتظر أن يشير هو أيضًا.")),
        .init(months: 12, title: LText("Cruising path", "مسار التنقّل"), how: LText("Line up sturdy furniture so they can walk along it holding on.", "رتّب أثاثًا متينًا في صف ليمشي بمحاذاته ممسكًا به.")),
        .init(months: 12, title: LText("In and out", "داخل وخارج"), how: LText("Give a bowl and some blocks: putting in and taking out is serious science at this age.", "أعطه وعاءً وبعض المكعبات: الإدخال والإخراج علمٌ حقيقي في هذا العمر.")),
        .init(months: 15, title: LText("Little helper", "المساعد الصغير"), how: LText("Ask for help with simple tasks: \"Give me the spoon.\" Celebrate every try.", "اطلب مساعدته في مهام بسيطة: «أعطني الملعقة». احتفل بكل محاولة.")),
        .init(months: 15, title: LText("Stack and topple", "ابنِ واهدم"), how: LText("Build a two-block tower together, then let them knock it down.", "ابنيا معًا برجًا من مكعبين ثم دعه يهدمه.")),
        .init(months: 15, title: LText("Narrate the day", "احكِ يومك"), how: LText("Describe what you're doing as you do it. Every word they hear is a word they'll learn.", "صف ما تفعله أثناء فعله. كل كلمة يسمعها كلمة سيتعلمها.")),
        .init(months: 18, title: LText("Body parts song", "أغنية أجزاء الجسم"), how: LText("Touch and name: nose, ears, tummy. Then ask them to show you.", "المس وسمِّ: الأنف، الأذنان، البطن. ثم اطلب منه أن يريك.")),
        .init(months: 18, title: LText("Crayon time", "وقت التلوين"), how: LText("Tape paper to the table and offer a chunky crayon for free scribbling.", "ثبّت ورقة على الطاولة وقدّم قلم تلوين سميكًا للخربشة الحرة.")),
        .init(months: 18, title: LText("Choices", "الخيارات"), how: LText("Offer two choices: \"Banana or apple?\" It builds words and independence.", "قدّم خيارين: «موز ولا تفاح؟» هذا يبني اللغة والاستقلالية.")),
        .init(months: 24, title: LText("Pretend play", "اللعب التخيّلي"), how: LText("Have a tea party with a doll. Ask what the doll wants to eat.", "أقيما حفلة شاي مع دمية. اسأله ماذا تريد الدمية أن تأكل.")),
        .init(months: 24, title: LText("Two-word echo", "صدى الكلمتين"), how: LText("When they say \"milk\", expand it: \"More milk.\" Gently model the next step.", "عندما يقول «حليب»، أكمل: «حليب أكثر». قدّم له الخطوة التالية بلطف.")),
        .init(months: 24, title: LText("Ball games", "ألعاب الكرة"), how: LText("Roll, kick and chase a soft ball outside.", "دحرجا الكرة واركلاها وطاردها في الخارج.")),
        .init(months: 30, title: LText("Color hunt", "البحث عن الألوان"), how: LText("Find everything red in the room together.", "ابحثا معًا عن كل الأشياء الحمراء في الغرفة.")),
        .init(months: 30, title: LText("Two-step tasks", "مهام من خطوتين"), how: LText("\"Pick up the teddy and put it on the bed.\" Praise the effort.", "«التقط الدبدوب وضعه على السرير». امدح المحاولة.")),
        .init(months: 30, title: LText("Jump together", "اقفزا معًا"), how: LText("Hold hands and jump on the spot, counting \"one, two, three!\"", "امسكا الأيدي واقفزا في المكان مع العد: «واحد، اثنان، ثلاثة!»")),
        .init(months: 36, title: LText("Story questions", "أسئلة القصة"), how: LText("While reading, ask \"What is the boy doing?\" and wait for the answer.", "أثناء القراءة اسأل: «ماذا يفعل الولد؟» وانتظر الإجابة.")),
        .init(months: 36, title: LText("Draw circles", "ارسما دوائر"), how: LText("Draw a circle and let them copy it — sun, ball, face.", "ارسم دائرة ودعه يقلّدها: شمس، كرة، وجه.")),
        .init(months: 36, title: LText("Dress-up", "لعبة الملابس"), how: LText("A box of old clothes and hats teaches dressing skills and imagination.", "صندوق من الملابس والقبعات القديمة يعلّم مهارات اللبس والخيال.")),
    ]
}
