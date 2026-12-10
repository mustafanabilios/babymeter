import Foundation

/// A short play idea for a parent and baby, matched to the CDC checkpoint the baby is working toward.
/// Built from the CDC "Learn the Signs. Act Early." activity suggestions and AAP play guidance.
struct PlayActivity: Identifiable, Hashable {
    enum Area: String, CaseIterable {
        case talk, move, senses, social, think

        var title: String {
            switch self {
            case .talk: tr("Talking", "الكلام")
            case .move: tr("Moving", "الحركة")
            case .senses: tr("Senses", "الحواس")
            case .social: tr("Feelings", "المشاعر")
            case .think: tr("Thinking", "التفكير")
            }
        }
    }

    /// Which little animation illustrates the activity.
    enum Motif: String {
        case talk, tummy, track, reach, mirror, peekaboo, book, blocks, ball, wave, music, hide, food, draw, jump, helper, bath, walk, colors, dress
    }

    let id: String
    let months: Int
    let area: Area
    let minutes: Int
    let motif: Motif
    let title: LText
    let how: LText
    let why: LText
}

enum Activities {
    /// Activities for the checkpoint the baby is working toward.
    static func forAge(devMonths: Double) -> [PlayActivity] {
        let cp = Milestones.currentCheckpoint(devMonths: devMonths)
        return all.filter { $0.months == cp }
    }

    /// Activities for the next checkpoint, as a peek at what's coming.
    static func next(devMonths: Double) -> (months: Int, items: [PlayActivity])? {
        let cp = Milestones.currentCheckpoint(devMonths: devMonths)
        guard let i = Milestones.checkpoints.firstIndex(of: cp), i + 1 < Milestones.checkpoints.count else { return nil }
        let n = Milestones.checkpoints[i + 1]
        return (n, all.filter { $0.months == n })
    }

    /// One pick per calendar day, so parents find something new each time they open the app.
    static func today(devMonths: Double, date: Date = .now) -> PlayActivity? {
        let pool = forAge(devMonths: devMonths)
        guard !pool.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return pool[day % pool.count]
    }

    static func activity(id: String) -> PlayActivity? { all.first { $0.id == id } }

    static let all: [PlayActivity] = [
        // MARK: 2 months
        .init(id: "a2-chat", months: 2, area: .talk, minutes: 5, motif: .talk,
              title: LText("Face-to-face chats", "حديث وجهًا لوجه"),
              how: LText("Hold your baby about 30 cm from your face and talk softly. Pause and let them \"answer\" with a sound or a smile.", "احمل طفلك على بُعد 30 سم تقريبًا من وجهك وكلّمه بهدوء. توقّف قليلًا ودعه «يرد» بصوت أو ابتسامة."),
              why: LText("Turn-taking is the root of conversation, long before words.", "تبادل الأدوار هو جذر الحديث، قبل الكلمات بكثير.")),
        .init(id: "a2-chest", months: 2, area: .move, minutes: 3, motif: .tummy,
              title: LText("Tummy time on your chest", "وقت البطن على صدرك"),
              how: LText("Lie back and rest your baby tummy-down on your chest. Talk to them so they lift their head to find your face.", "استلقِ وضع طفلك على بطنه فوق صدرك. كلّمه ليرفع رأسه باحثًا عن وجهك."),
              why: LText("Builds the neck and shoulder strength needed for rolling and sitting.", "يقوّي الرقبة والكتفين اللازمين للتقلب والجلوس.")),
        .init(id: "a2-rattle", months: 2, area: .senses, minutes: 3, motif: .track,
              title: LText("Follow the rattle", "تتبّع الخشخيشة"),
              how: LText("Move a rattle slowly from side to side in front of their eyes and watch them track it.", "حرّك خشخيشة ببطء من جانب إلى آخر أمام عينيه ولاحظ كيف يتابعها."),
              why: LText("Trains the eyes to follow moving things smoothly.", "يدرّب العينين على متابعة الأشياء المتحركة بسلاسة.")),
        .init(id: "a2-song", months: 2, area: .social, minutes: 5, motif: .music,
              title: LText("The same song", "الأغنية نفسها"),
              how: LText("Sing one short song at every nappy change. Watch for a calm face or a smile when it starts.", "غنِّ أغنية قصيرة واحدة عند كل تغيير حفاض، ولاحظ الهدوء أو الابتسامة عند بدايتها."),
              why: LText("Repetition helps babies feel safe and predict what comes next.", "التكرار يشعر الطفل بالأمان ويساعده على توقّع ما سيأتي.")),
        .init(id: "a2-bath", months: 2, area: .senses, minutes: 5, motif: .bath,
              title: LText("Warm water play", "اللعب بالماء الدافئ"),
              how: LText("During the bath, gently trickle warm water on their tummy and name it: \"Water. Warm water.\"", "أثناء الحمّام اسكب ماءً دافئًا برفق على بطنه وسمِّه: «ماء. ماء دافئ»."),
              why: LText("New feelings plus your words connect touch to language.", "الإحساس الجديد مع كلماتك يربط اللمس باللغة.")),

        // MARK: 4 months
        .init(id: "a4-coo", months: 4, area: .talk, minutes: 5, motif: .talk,
              title: LText("Copy their coos", "قلّد مناغاته"),
              how: LText("When your baby coos, coo back the same sound. Then wait for their reply.", "عندما يناغي طفلك، ردّ بالصوت نفسه، ثم انتظر رده."),
              why: LText("Hearing their own sounds back teaches that talking goes both ways.", "سماع أصواته منك يعلّمه أن الحديث يسير في الاتجاهين.")),
        .init(id: "a4-reach", months: 4, area: .move, minutes: 5, motif: .reach,
              title: LText("Reach and grab", "مدّ اليد والإمساك"),
              how: LText("Hold a soft toy just within reach during tummy time so they stretch and swipe for it.", "ضع لعبة طرية في متناول يده أثناء وقت البطن ليتمدد ويحاول الإمساك بها."),
              why: LText("Hand-eye teamwork starts with swipes like these.", "التنسيق بين اليد والعين يبدأ بمحاولات كهذه.")),
        .init(id: "a4-mirror", months: 4, area: .social, minutes: 3, motif: .mirror,
              title: LText("Mirror smiles", "ابتسامات المرآة"),
              how: LText("Show your baby a safe mirror and point to their reflection: \"Who's that?\"", "أرِ طفلك مرآة آمنة وأشر إلى صورته: «مين هذا؟»"),
              why: LText("Faces are a baby's favourite thing to study, especially their own.", "الوجوه أحب ما يتأمله الطفل، خاصة وجهه.")),
        .init(id: "a4-roll", months: 4, area: .move, minutes: 5, motif: .ball,
              title: LText("Roll toward the toy", "تقلّب نحو اللعبة"),
              how: LText("Place a favourite toy to one side while they lie on their back, so they twist and reach for it.", "ضع لعبته المفضلة بجانبه وهو على ظهره ليلتف ويمد يده نحوها."),
              why: LText("Twisting to reach is the first step of rolling over.", "الالتفاف للوصول أول خطوة في التقلب.")),
        .init(id: "a4-book", months: 4, area: .talk, minutes: 5, motif: .book,
              title: LText("First picture book", "أول كتاب صور"),
              how: LText("Show a high-contrast board book and name each picture slowly.", "اعرض كتابًا بصور واضحة الألوان وسمِّ كل صورة ببطء."),
              why: LText("The rhythm of your reading voice builds early listening.", "إيقاع صوتك وأنت تقرأ يبني الإصغاء المبكر.")),

        // MARK: 6 months
        .init(id: "a6-peek", months: 6, area: .social, minutes: 5, motif: .peekaboo,
              title: LText("Peek-a-boo", "لعبة الاختباء"),
              how: LText("Hide your face behind your hands and reappear with a smile. Repeat and let them laugh.", "أخفِ وجهك بيديك ثم أظهره بابتسامة. كرّر ودعه يضحك."),
              why: LText("Builds trust that you always come back.", "يبني ثقته بأنك تعود دائمًا.")),
        .init(id: "a6-name", months: 6, area: .talk, minutes: 5, motif: .talk,
              title: LText("Name what they see", "سمِّ ما يراه"),
              how: LText("When your baby looks at something, name it: \"Ball. A red ball.\" Short, warm, repeated.", "عندما ينظر إلى شيء سمِّه له: «كرة. كرة حمراء». كلمات قصيرة ودافئة ومكررة."),
              why: LText("Understanding words comes months before saying them.", "فهم الكلمات يسبق نطقها بأشهر.")),
        .init(id: "a6-sit", months: 6, area: .move, minutes: 5, motif: .blocks,
              title: LText("Supported sitting play", "اللعب جالسًا بسند"),
              how: LText("Sit them between your legs with toys in front, so they practise balance safely.", "أجلسه بين ساقيك والألعاب أمامه، ليتدرب على التوازن بأمان."),
              why: LText("Reaching while sitting strengthens the core for sitting alone.", "المدّ وهو جالس يقوّي جذعه ليجلس وحده.")),
        .init(id: "a6-taste", months: 6, area: .senses, minutes: 10, motif: .food,
              title: LText("New tastes", "مذاقات جديدة"),
              how: LText("Offer a small spoon of a new soft food and name it. Let them touch and squish it too.", "قدّم ملعقة صغيرة من طعام طري جديد وسمِّه، ودعه يلمسه ويعصره أيضًا."),
              why: LText("Mess is learning: touch helps babies accept new foods.", "الفوضى تعلّم: اللمس يساعده على تقبّل الأطعمة الجديدة.")),
        .init(id: "a6-bang", months: 6, area: .think, minutes: 5, motif: .music,
              title: LText("Bang and listen", "اطرق واسمع"),
              how: LText("Give two safe objects (a wooden spoon and a pot) and let them bang. Copy their rhythm.", "أعطه شيئين آمنين (ملعقة خشب وقِدر) ودعه يطرق، ثم قلّد إيقاعه."),
              why: LText("Cause and effect: \"I did that!\" is a big idea.", "السبب والنتيجة: «أنا فعلت هذا!» فكرة كبيرة.")),

        // MARK: 9 months
        .init(id: "a9-hide", months: 9, area: .think, minutes: 5, motif: .hide,
              title: LText("Where did it go?", "وين راحت؟"),
              how: LText("Hide a toy under a blanket while they watch and let them find it.", "أخفِ لعبة تحت غطاء أمام عينيه ودعه يجدها."),
              why: LText("Learning that things still exist when hidden is a thinking milestone.", "معرفة أن الأشياء موجودة وإن اختفت مرحلة مهمة في التفكير.")),
        .init(id: "a9-wave", months: 9, area: .social, minutes: 2, motif: .wave,
              title: LText("Wave and say bye-bye", "لوّح وقل باي باي"),
              how: LText("Wave every time someone leaves the room. Help their hand wave too.", "لوّح كلما غادر أحد الغرفة، وساعد يده على التلويح."),
              why: LText("Babies learn gestures before words.", "يتعلم الأطفال الإشارات قبل الكلمات.")),
        .init(id: "a9-finger", months: 9, area: .move, minutes: 10, motif: .food,
              title: LText("Finger foods", "طعام الأصابع"),
              how: LText("Offer soft, small pieces of safe food so they practise picking up with thumb and finger.", "قدّم قطعًا صغيرة وطرية من طعام آمن ليتدرب على الالتقاط بالإبهام والسبابة."),
              why: LText("The pincer grasp is the start of feeding themselves.", "الالتقاط بالإصبعين بداية إطعام نفسه.")),
        .init(id: "a9-crawl", months: 9, area: .move, minutes: 10, motif: .ball,
              title: LText("Pillow mountain", "جبل الوسائد"),
              how: LText("Make a small, soft obstacle of cushions and sit on the other side calling their name.", "اصنع عائقًا صغيرًا طريًا من الوسائد واجلس في الجهة الأخرى تناديه باسمه."),
              why: LText("Climbing over things builds strength and planning.", "التسلق فوق الأشياء يبني القوة والتخطيط.")),
        .init(id: "a9-cups", months: 9, area: .think, minutes: 5, motif: .blocks,
              title: LText("Cups in cups", "كوب في كوب"),
              how: LText("Give two or three plastic cups of different sizes. Show how one fits inside another.", "أعطه كوبين أو ثلاثة بأحجام مختلفة، وأرِه كيف يدخل أحدها في الآخر."),
              why: LText("Early problem solving: big, small, in, out.", "حل مشكلات مبكر: كبير، صغير، داخل، خارج.")),

        // MARK: 12 months
        .init(id: "a12-read", months: 12, area: .talk, minutes: 5, motif: .book,
              title: LText("Read and point", "اقرأ وأشِر"),
              how: LText("Read a picture book and point: \"Where's the cat?\" Wait for them to point too.", "اقرأ كتاب صور وأشِر: «وين القطة؟» وانتظر أن يشير هو أيضًا."),
              why: LText("Pointing is how babies ask questions before they can talk.", "الإشارة طريقة الطفل في السؤال قبل أن يتكلم.")),
        .init(id: "a12-cruise", months: 12, area: .move, minutes: 10, motif: .walk,
              title: LText("Cruising path", "مسار التنقّل"),
              how: LText("Line up sturdy furniture so they can walk along it holding on. Put a toy at the end.", "رتّب أثاثًا متينًا في صف ليمشي بمحاذاته ممسكًا به، وضع لعبة في نهايته."),
              why: LText("Cruising builds the balance for first independent steps.", "التنقّل ممسكًا يبني التوازن للخطوات الأولى.")),
        .init(id: "a12-inout", months: 12, area: .think, minutes: 5, motif: .blocks,
              title: LText("In and out", "داخل وخارج"),
              how: LText("Give a bowl and some blocks: putting in and taking out is serious science at this age.", "أعطه وعاءً وبعض المكعبات: الإدخال والإخراج علمٌ حقيقي في هذا العمر."),
              why: LText("Practises letting go on purpose, a new hand skill.", "يتدرب على الإفلات المقصود، مهارة جديدة لليد.")),
        .init(id: "a12-ball", months: 12, area: .social, minutes: 5, motif: .ball,
              title: LText("Roll it back", "دحرجها إليّ"),
              how: LText("Sit facing each other and roll a soft ball back and forth. Cheer every roll.", "اجلسا متقابلين ودحرجا كرة طرية ذهابًا وإيابًا، وشجّع كل دحرجة."),
              why: LText("Taking turns is the start of playing with others.", "تبادل الأدوار بداية اللعب مع الآخرين.")),
        .init(id: "a12-song", months: 12, area: .talk, minutes: 5, motif: .music,
              title: LText("Action songs", "أغاني الحركات"),
              how: LText("Sing a song with hand movements and pause before the action. Let them fill it in.", "غنِّ أغنية فيها حركات يد، وتوقف قبل الحركة ودعه يكملها."),
              why: LText("Pausing invites them to join, the way conversation works.", "التوقف يدعوه للمشاركة، كما في الحديث.")),

        // MARK: 15 months
        .init(id: "a15-help", months: 15, area: .social, minutes: 5, motif: .helper,
              title: LText("Little helper", "المساعد الصغير"),
              how: LText("Ask for help with simple tasks: \"Give me the spoon.\" Celebrate every try.", "اطلب مساعدته في مهام بسيطة: «أعطني الملعقة». احتفل بكل محاولة."),
              why: LText("Following one-step requests shows growing understanding.", "تنفيذ طلب من خطوة واحدة يدل على فهم متنامٍ.")),
        .init(id: "a15-stack", months: 15, area: .think, minutes: 5, motif: .blocks,
              title: LText("Stack and topple", "ابنِ واهدم"),
              how: LText("Build a two-block tower together, then let them knock it down.", "ابنيا معًا برجًا من مكعبين ثم دعه يهدمه."),
              why: LText("Stacking takes steady hands; toppling is pure joy.", "البناء يحتاج يدًا ثابتة، والهدم فرح خالص.")),
        .init(id: "a15-narrate", months: 15, area: .talk, minutes: 5, motif: .talk,
              title: LText("Narrate the day", "احكِ يومك"),
              how: LText("Describe what you're doing as you do it: \"I'm washing the cup. Splash!\"", "صف ما تفعله أثناء فعله: «أغسل الكوب. طرطشة!»"),
              why: LText("Every word they hear is a word they'll learn.", "كل كلمة يسمعها كلمة سيتعلمها.")),
        .init(id: "a15-walk", months: 15, area: .move, minutes: 10, motif: .walk,
              title: LText("Push-along walk", "المشي مع الدفع"),
              how: LText("Let them push a sturdy box or toy cart across the room.", "دعه يدفع صندوقًا متينًا أو عربة ألعاب عبر الغرفة."),
              why: LText("Pushing steadies wobbly new walkers.", "الدفع يثبّت خطوات المشاة الجدد.")),
        .init(id: "a15-colors", months: 15, area: .senses, minutes: 5, motif: .colors,
              title: LText("Texture box", "صندوق الملامس"),
              how: LText("Fill a box with safe things that feel different: soft, bumpy, smooth. Name each one.", "املأ صندوقًا بأشياء آمنة مختلفة الملمس: ناعم، خشن، أملس. وسمِّ كلًّا منها."),
              why: LText("Touch words (soft, rough) grow vocabulary.", "كلمات اللمس (ناعم، خشن) تزيد مفرداته.")),

        // MARK: 18 months
        .init(id: "a18-body", months: 18, area: .talk, minutes: 5, motif: .music,
              title: LText("Body parts song", "أغنية أجزاء الجسم"),
              how: LText("Touch and name: nose, ears, tummy. Then ask them to show you.", "المس وسمِّ: الأنف، الأذنان، البطن. ثم اطلب منه أن يريك."),
              why: LText("Pointing to body parts is a CDC milestone at this age.", "الإشارة إلى أجزاء الجسم من مهارات هذا العمر.")),
        .init(id: "a18-crayon", months: 18, area: .move, minutes: 10, motif: .draw,
              title: LText("Crayon time", "وقت التلوين"),
              how: LText("Tape paper to the table and offer a chunky crayon for free scribbling.", "ثبّت ورقة على الطاولة وقدّم قلم تلوين سميكًا للخربشة الحرة."),
              why: LText("Scribbles today are letters in a few years.", "خربشات اليوم حروف بعد سنوات قليلة.")),
        .init(id: "a18-choice", months: 18, area: .social, minutes: 2, motif: .helper,
              title: LText("Two choices", "خياران"),
              how: LText("Offer two choices: \"Banana or apple?\" Hold them up so they can point.", "قدّم خيارين: «موز ولا تفاح؟» وارفعهما ليشير إلى أحدهما."),
              why: LText("Choosing builds words and a sense of control.", "الاختيار يبني اللغة والإحساس بالتحكم.")),
        .init(id: "a18-dress", months: 18, area: .think, minutes: 5, motif: .dress,
              title: LText("Hat on, hat off", "القبعة على الرأس"),
              how: LText("Put a hat on a teddy, then on you, then on them. Laugh when it falls.", "ضع قبعة على الدبدوب، ثم عليك، ثم عليه، واضحكا حين تسقط."),
              why: LText("Early pretend play: objects can belong to anyone.", "بداية اللعب التخيّلي: الأشياء يمكن أن تكون لأي أحد.")),
        .init(id: "a18-ball", months: 18, area: .move, minutes: 10, motif: .ball,
              title: LText("Kick the ball", "اركل الكرة"),
              how: LText("Outside, show a gentle kick and let them try while holding your hand.", "في الخارج أرِه ركلة لطيفة ودعه يجرب وهو ممسك بيدك."),
              why: LText("Standing on one foot for a moment trains balance.", "الوقوف لحظة على قدم واحدة يدرّب التوازن.")),

        // MARK: 24 months
        .init(id: "a24-pretend", months: 24, area: .social, minutes: 10, motif: .helper,
              title: LText("Pretend tea party", "حفلة شاي تخيّلية"),
              how: LText("Have a tea party with a doll. Ask what the doll wants to eat.", "أقيما حفلة شاي مع دمية، واسأله ماذا تريد الدمية أن تأكل."),
              why: LText("Pretend play grows imagination and caring.", "اللعب التخيّلي يكبّر الخيال والرعاية.")),
        .init(id: "a24-echo", months: 24, area: .talk, minutes: 5, motif: .talk,
              title: LText("Two-word echo", "صدى الكلمتين"),
              how: LText("When they say \"milk\", expand it: \"More milk.\" Gently model the next step.", "عندما يقول «حليب»، أكمل: «حليب أكثر». قدّم له الخطوة التالية بلطف."),
              why: LText("Two-word phrases are a 2-year milestone.", "الجمل من كلمتين من مهارات عمر السنتين.")),
        .init(id: "a24-ball", months: 24, area: .move, minutes: 10, motif: .ball,
              title: LText("Ball games", "ألعاب الكرة"),
              how: LText("Roll, kick and chase a soft ball outside.", "دحرجا الكرة واركلاها وطارداها في الخارج."),
              why: LText("Running and kicking build coordination.", "الركض والركل يبنيان التنسيق.")),
        .init(id: "a24-sort", months: 24, area: .think, minutes: 5, motif: .colors,
              title: LText("Sort by color", "رتّب حسب اللون"),
              how: LText("Put out red and blue bowls and sort toys into them together.", "ضع وعاءين أحمر وأزرق ورتّبا الألعاب فيهما معًا."),
              why: LText("Sorting is the beginning of maths thinking.", "الترتيب بداية التفكير الرياضي.")),
        .init(id: "a24-jump", months: 24, area: .move, minutes: 5, motif: .jump,
              title: LText("Jump like a frog", "اقفز كالضفدع"),
              how: LText("Crouch and jump together, saying \"ribbit!\" each time.", "انحنيا واقفزا معًا وقولا «نق!» في كل مرة."),
              why: LText("Two-foot jumps are a big-body milestone.", "القفز بالقدمين معًا مهارة حركية كبيرة.")),

        // MARK: 30 months
        .init(id: "a30-colors", months: 30, area: .think, minutes: 5, motif: .colors,
              title: LText("Color hunt", "البحث عن الألوان"),
              how: LText("Find everything red in the room together.", "ابحثا معًا عن كل الأشياء الحمراء في الغرفة."),
              why: LText("Naming colors sharpens attention and words.", "تسمية الألوان تقوّي الانتباه والكلمات.")),
        .init(id: "a30-twostep", months: 30, area: .talk, minutes: 2, motif: .helper,
              title: LText("Two-step tasks", "مهام من خطوتين"),
              how: LText("\"Pick up the teddy and put it on the bed.\" Praise the effort.", "«التقط الدبدوب وضعه على السرير». امدح المحاولة."),
              why: LText("Following two steps shows growing memory.", "تنفيذ خطوتين يدل على ذاكرة تنمو.")),
        .init(id: "a30-jump", months: 30, area: .move, minutes: 5, motif: .jump,
              title: LText("Jump together", "اقفزا معًا"),
              how: LText("Hold hands and jump on the spot, counting \"one, two, three!\"", "امسكا الأيدي واقفزا في المكان مع العد: «واحد، اثنان، ثلاثة!»"),
              why: LText("Counting while moving makes numbers fun.", "العد أثناء الحركة يجعل الأرقام ممتعة.")),
        .init(id: "a30-draw", months: 30, area: .move, minutes: 10, motif: .draw,
              title: LText("Lines and dots", "خطوط ونقاط"),
              how: LText("Draw a line and a dot, then hand them the crayon to copy.", "ارسم خطًا ونقطة ثم أعطه القلم ليقلّد."),
              why: LText("Copying shapes trains the hand for writing.", "تقليد الأشكال يدرّب اليد على الكتابة.")),

        // MARK: 36 months
        .init(id: "a36-story", months: 36, area: .talk, minutes: 10, motif: .book,
              title: LText("Story questions", "أسئلة القصة"),
              how: LText("While reading, ask \"What is the boy doing?\" and wait for the answer.", "أثناء القراءة اسأل: «ماذا يفعل الولد؟» وانتظر الإجابة."),
              why: LText("Talking about stories builds early reading skills.", "الحديث عن القصص يبني مهارات القراءة المبكرة.")),
        .init(id: "a36-circle", months: 36, area: .move, minutes: 10, motif: .draw,
              title: LText("Draw circles", "ارسما دوائر"),
              how: LText("Draw a circle and let them copy it: sun, ball, face.", "ارسم دائرة ودعه يقلّدها: شمس، كرة، وجه."),
              why: LText("Copying a circle is a 3-year milestone.", "تقليد الدائرة من مهارات عمر 3 سنوات.")),
        .init(id: "a36-dress", months: 36, area: .social, minutes: 15, motif: .dress,
              title: LText("Dress-up box", "صندوق الملابس"),
              how: LText("A box of old clothes and hats teaches dressing skills and imagination.", "صندوق من الملابس والقبعات القديمة يعلّم مهارات اللبس والخيال."),
              why: LText("Putting on clothes alone is a big step toward independence.", "اللبس وحده خطوة كبيرة نحو الاستقلالية.")),
        .init(id: "a36-walk", months: 36, area: .move, minutes: 15, motif: .walk,
              title: LText("Nature walk", "نزهة في الطبيعة"),
              how: LText("Walk outside and collect three things: a leaf, a stone, a stick. Talk about each.", "امشيا في الخارج واجمعا ثلاثة أشياء: ورقة شجر، حجر، عود. وتحدثا عن كل منها."),
              why: LText("Describing finds grows rich, detailed language.", "وصف ما يجده ينمّي لغة غنية ومفصّلة.")),
    ]
}

/// Which activities a family marked as done, per baby, per day.
enum ActivityLog {
    private static func key(_ baby: String) -> String { "activities.done.\(baby)" }

    static func doneIDs(baby: String) -> [String: Date] {
        let raw = UserDefaults.standard.dictionary(forKey: key(baby)) as? [String: Double] ?? [:]
        return raw.mapValues { Date(timeIntervalSince1970: $0) }
    }

    static func isDoneToday(_ id: String, baby: String) -> Bool {
        guard let date = doneIDs(baby: baby)[id] else { return false }
        return Calendar.current.isDateInToday(date)
    }

    static func markDone(_ id: String, baby: String) {
        var raw = UserDefaults.standard.dictionary(forKey: key(baby)) as? [String: Double] ?? [:]
        raw[id] = Date.now.timeIntervalSince1970
        UserDefaults.standard.set(raw, forKey: key(baby))
    }

    static func count(baby: String) -> Int { doneIDs(baby: baby).count }
}
