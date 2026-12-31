import Foundation

// MARK: - First tastes: what to offer, and how
//
// Sources: CDC "When, What, and How to Introduce Solid Foods", "Choking Hazards" and "Foods and Drinks to Avoid or
// Limit"; AAP (healthychildren.org) on choking and food allergy; NIAID addendum guidelines on peanut (2017);
// WHO guideline for complementary feeding, 6–23 months (2023).
// General information. No amounts and no doses: how much is up to the baby and the pediatrician.

enum FoodGroup: String, CaseIterable, Identifiable {
    case protein, vegetable, fruit, grain, dairy
    var id: String { rawValue }

    var title: LText {
        switch self {
        case .protein: LText("Iron & protein", "حديد وبروتين")
        case .vegetable: LText("Vegetables", "خضار")
        case .fruit: LText("Fruit", "فواكه")
        case .grain: LText("Grains", "حبوب")
        case .dairy: LText("Dairy", "ألبان")
        }
    }
}

/// The nine foods behind most food allergies (CDC / FDA list).
enum Allergen: String, CaseIterable, Identifiable {
    case egg, peanut, milk, wheat, treeNut, sesame, soy, fish, shellfish
    var id: String { rawValue }

    var title: LText {
        switch self {
        case .egg: LText("Egg", "بيض")
        case .peanut: LText("Peanut", "فول سوداني")
        case .milk: LText("Cow's milk foods", "منتجات حليب البقر")
        case .wheat: LText("Wheat", "قمح")
        case .treeNut: LText("Tree nuts", "مكسرات")
        case .sesame: LText("Sesame", "سمسم")
        case .soy: LText("Soy", "صويا")
        case .fish: LText("Fish", "سمك")
        case .shellfish: LText("Shellfish", "قشريات ومحار")
        }
    }

    var emoji: String {
        switch self {
        case .egg: "🥚"
        case .peanut: "🥜"
        case .milk: "🥛"
        case .wheat: "🌾"
        case .treeNut: "🌰"
        case .sesame: "🥯"
        case .soy: "🫛"
        case .fish: "🐟"
        case .shellfish: "🦐"
        }
    }
}

struct Food: Identifiable, Hashable {
    let id: String
    let emoji: String
    let name: LText
    let group: FoodGroup
    var allergen: Allergen? = nil
    /// A good source of iron, which babies need from about 6 months.
    var iron = false
    /// First tastes, from about 6 months.
    let first: LText
    /// Later, once the baby picks up and chews soft pieces (about 9 months on).
    let later: LText
    /// What makes this food risky, and how to take the risk out.
    var care: LText? = nil

    static func == (a: Food, b: Food) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum FoodCatalog {
    static let ownPrefix = "own:"

    static func food(_ id: String) -> Food? { byID[id] ?? own(id) }

    static func name(_ id: String) -> String { food(id)?.name.text ?? id }

    /// A food the parent typed in.
    static func own(_ id: String) -> Food? {
        guard id.hasPrefix(ownPrefix) else { return nil }
        let name = String(id.dropFirst(ownPrefix.count))
        return Food(id: id, emoji: "🍽️", name: LText(name, name), group: .grain,
                    first: LText("Smooth and soft, with nothing to chew.", "ناعم وطري، بلا شيء يحتاج إلى مضغ."),
                    later: LText("Soft enough to mash between two fingers, in small pieces.", "طري بحيث يُهرس بين إصبعين، وبقطع صغيرة."),
                    care: LText("Check the label for the common allergens and for honey.", "اقرأ الملصق بحثًا عن مسببات الحساسية الشائعة والعسل."))
    }

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static let all: [Food] = [
        // Iron & protein
        Food(id: "beef", emoji: "🥩", name: LText("Beef or lamb", "لحم بقر أو خروف"), group: .protein, iron: true,
             first: LText("Cook until very tender, then blend smooth with its cooking water or milk feed.", "اطبخه حتى يطرى جدًا، ثم اخلطه ناعمًا مع ماء الطبخ أو حليبه."),
             later: LText("Minced or finely shredded, moist and soft.", "مفروم أو منسّل ناعمًا، رطب وطري."),
             care: LText("Tough or large chunks of meat are a choking risk.", "قطع اللحم الكبيرة أو القاسية خطر اختناق.")),
        Food(id: "chicken", emoji: "🍗", name: LText("Chicken or turkey", "دجاج أو حبش"), group: .protein, iron: true,
             first: LText("Take off skin and bones, cook well, blend smooth.", "انزع الجلد والعظم، اطبخه جيدًا واخلطه ناعمًا."),
             later: LText("Finely shredded or minced, kept moist.", "منسّل ناعمًا أو مفروم، ومحافظ على رطوبته."),
             care: LText("Check with your fingers for small bones.", "تحسّس بأصابعك بحثًا عن العظام الصغيرة.")),
        Food(id: "lentils", emoji: "🍲", name: LText("Lentils", "عدس"), group: .protein, iron: true,
             first: LText("Cook until they fall apart and mash smooth, like a thick soup.", "اطبخه حتى يذوب واهرسه ناعمًا كشوربة سميكة."),
             later: LText("Soft and lightly mashed, or in a thick stew.", "طري ومهروس قليلًا، أو في يخنة سميكة.")),
        Food(id: "beans", emoji: "🫘", name: LText("Beans or chickpeas", "فاصولياء أو حمص"), group: .protein, iron: true,
             first: LText("Cook very soft and mash smooth. Skins off is easier.", "اطبخها طرية جدًا واهرسها ناعمة. الأسهل بلا قشر."),
             later: LText("Squash each one flat.", "اسحق كل حبة حتى تصبح مسطحة."),
             care: LText("Whole beans and chickpeas are a choking risk.", "الحبات الكاملة خطر اختناق.")),
        Food(id: "egg", emoji: "🥚", name: LText("Egg", "بيض"), group: .protein, allergen: .egg, iron: true,
             first: LText("Cook until yolk and white are both firm, then mash with milk feed or yogurt.", "اطهه حتى يجمد الصفار والبياض، ثم اهرسه مع حليبه أو اللبن."),
             later: LText("Soft strips of well-cooked omelet.", "شرائح طرية من أومليت مطبوخ جيدًا."),
             care: LText("Never raw or runny.", "لا تقدّمه نيئًا أو سائلًا.")),
        Food(id: "fish", emoji: "🐟", name: LText("Fish", "سمك"), group: .protein, allergen: .fish, iron: false,
             first: LText("Salmon, cod or sardine: cook through, take out every bone, mash smooth.", "سلمون أو قد أو سردين: اطبخه جيدًا، انزع كل الحسك، واهرسه ناعمًا."),
             later: LText("Soft flakes, checked again for bones.", "رقائق طرية، بعد فحصها مرة ثانية من الحسك."),
             care: LText("Skip fish high in mercury: shark, swordfish, king mackerel, marlin and bigeye tuna.", "تجنب الأسماك عالية الزئبق: القرش وأبو سيف والإسقمري الملكي والمارلين والتونة كبيرة العين.")),
        Food(id: "shrimp", emoji: "🦐", name: LText("Shrimp or other shellfish", "جمبري أو قشريات"), group: .protein, allergen: .shellfish, iron: false,
             first: LText("Cook through and blend into a food your baby already knows.", "اطبخه جيدًا واخلطه مع طعام يعرفه طفلك."),
             later: LText("Chop very finely. It is springy and hard to chew.", "افرمه ناعمًا جدًا، فهو مطاطي وصعب المضغ."),
             care: LText("A whole shrimp is a choking risk.", "حبة الجمبري الكاملة خطر اختناق.")),
        Food(id: "peanut", emoji: "🥜", name: LText("Smooth peanut butter", "زبدة فول سوداني ناعمة"), group: .protein, allergen: .peanut,
             first: LText("Stir a little into warm water, milk feed or cereal until it is thin and runny.", "ذوّب القليل منها في ماء دافئ أو حليبه أو الحبوب حتى تصبح خفيفة وسائلة."),
             later: LText("Thinly spread on soft toast strips, or stirred into yogurt.", "طبقة رقيقة على شرائح خبز طرية، أو مخلوطة باللبن."),
             care: LText("Never whole or chopped nuts, and never a spoonful: it sticks in the throat. No added sugar or honey.", "لا مكسرات كاملة أو مقطّعة، ولا ملعقة منها وحدها لأنها تلتصق بالحلق. بلا سكر أو عسل.")),
        Food(id: "almond", emoji: "🌰", name: LText("Smooth nut butter (almond, cashew)", "زبدة مكسرات ناعمة (لوز، كاجو)"), group: .protein, allergen: .treeNut,
             first: LText("Thin it with warm water or milk feed until runny. One kind of nut at a time.", "خفّفها بماء دافئ أو حليبه حتى تسيل. نوع واحد كل مرة."),
             later: LText("Thinly spread, or stirred into porridge.", "طبقة رقيقة، أو مخلوطة بالعصيدة."),
             care: LText("Whole or chopped nuts wait until at least 4 years.", "المكسرات الكاملة أو المقطّعة تنتظر حتى 4 سنوات على الأقل.")),
        Food(id: "tahini", emoji: "🥣", name: LText("Tahini", "طحينة"), group: .protein, allergen: .sesame,
             first: LText("Stir a little into a vegetable purée or yogurt until smooth.", "اخلط القليل منها مع خضار مهروسة أو لبن حتى تنعم."),
             later: LText("Mixed into smooth hummus, or thin on soft bread.", "مع حمص ناعم، أو طبقة رقيقة على خبز طري."),
             care: LText("Thin it well: thick tahini is sticky.", "خفّفها جيدًا، فالطحينة السميكة لزجة.")),
        Food(id: "tofu", emoji: "🫛", name: LText("Tofu", "توفو"), group: .protein, allergen: .soy, iron: true,
             first: LText("Soft tofu, mashed smooth.", "توفو طري مهروس ناعمًا."),
             later: LText("Soft strips your baby can hold.", "شرائح طرية يستطيع طفلك إمساكها.")),

        // Vegetables
        Food(id: "carrot", emoji: "🥕", name: LText("Carrot", "جزر"), group: .vegetable,
             first: LText("Cook until a fork mashes it easily, then purée.", "اطبخه حتى يُهرس بالشوكة بسهولة، ثم اهرسه ناعمًا."),
             later: LText("Well-cooked, soft sticks or small pieces.", "أصابع أو قطع صغيرة مطبوخة وطرية."),
             care: LText("Raw carrot is a choking risk.", "الجزر النيء خطر اختناق.")),
        Food(id: "sweetpotato", emoji: "🍠", name: LText("Sweet potato", "بطاطا حلوة"), group: .vegetable,
             first: LText("Steam or bake, then mash smooth.", "اطبخها على البخار أو بالفرن، ثم اهرسها ناعمة."),
             later: LText("Soft wedges to hold.", "أصابع طرية يمسكها.")),
        Food(id: "potato", emoji: "🥔", name: LText("Potato", "بطاطا"), group: .vegetable,
             first: LText("Boil and mash with milk feed. No salt.", "اسلقها واهرسها مع حليبه. بلا ملح."),
             later: LText("Soft cooked pieces.", "قطع مطبوخة طرية.")),
        Food(id: "pumpkin", emoji: "🎃", name: LText("Pumpkin or squash", "قرع أو يقطين"), group: .vegetable,
             first: LText("Cook soft and mash smooth.", "اطبخه حتى يطرى واهرسه ناعمًا."),
             later: LText("Soft cubes that squash between two fingers.", "مكعبات طرية تُهرس بين إصبعين.")),
        Food(id: "zucchini", emoji: "🥒", name: LText("Zucchini", "كوسا"), group: .vegetable,
             first: LText("Steam without the skin and mash.", "اطبخها على البخار بلا قشر واهرسها."),
             later: LText("Soft cooked half-moons or sticks.", "أصابع أو أنصاف دوائر مطبوخة وطرية.")),
        Food(id: "broccoli", emoji: "🥦", name: LText("Broccoli or cauliflower", "بروكلي أو قرنبيط"), group: .vegetable,
             first: LText("Steam very soft and purée.", "اطبخه على البخار حتى يطرى جدًا واهرسه."),
             later: LText("A soft floret with a stem to hold.", "زهرة طرية لها ساق يمسكها.")),
        Food(id: "peas", emoji: "🫛", name: LText("Peas or green beans", "بازلاء أو فاصولياء خضراء"), group: .vegetable,
             first: LText("Cook soft and purée smooth.", "اطبخها حتى تطرى واهرسها ناعمة."),
             later: LText("Squash each pea flat; cut beans small.", "اسحق كل حبة بازلاء، وقطّع الفاصولياء صغيرة.")),
        Food(id: "spinach", emoji: "🥬", name: LText("Spinach or leafy greens", "سبانخ أو ورقيات"), group: .vegetable, iron: true,
             first: LText("Cook well and blend into another vegetable or lentils.", "اطبخها جيدًا واخلطها مع خضار أخرى أو عدس."),
             later: LText("Finely chopped in egg, rice or stew.", "مفرومة ناعمًا مع البيض أو الأرز أو اليخنة.")),
        Food(id: "tomato", emoji: "🍅", name: LText("Tomato", "بندورة"), group: .vegetable,
             first: LText("Cooked, without skin and seeds, mashed into a sauce.", "مطبوخة بلا قشر ولا بذور، مهروسة كصلصة."),
             later: LText("Ripe, peeled, in small soft pieces.", "ناضجة ومقشرة، بقطع صغيرة طرية."),
             care: LText("Cut cherry tomatoes into small pieces, never whole.", "قطّع البندورة الكرزية قطعًا صغيرة، ولا تقدّمها كاملة.")),
        Food(id: "eggplant", emoji: "🍆", name: LText("Eggplant", "باذنجان"), group: .vegetable,
             first: LText("Bake, take off the skin, mash the inside.", "اخبزه وانزع القشر واهرس اللب."),
             later: LText("Soft strips without skin.", "شرائح طرية بلا قشر.")),
        Food(id: "beet", emoji: "🥗", name: LText("Beetroot", "شمندر"), group: .vegetable,
             first: LText("Cook very soft and purée. Poop and pee may turn pink.", "اطبخه حتى يطرى جدًا واهرسه. قد يصبح البراز أو البول ورديًا."),
             later: LText("Soft cooked small pieces.", "قطع صغيرة مطبوخة وطرية.")),
        Food(id: "pepper", emoji: "🫑", name: LText("Bell pepper", "فليفلة حلوة"), group: .vegetable,
             first: LText("Roast, peel and blend.", "اشوها وقشّرها واخلطها."),
             later: LText("Soft roasted strips without skin.", "شرائح مشوية طرية بلا قشر."),
             care: LText("Raw pepper is hard to chew.", "الفليفلة النيئة صعبة المضغ.")),

        // Fruit
        Food(id: "avocado", emoji: "🥑", name: LText("Avocado", "أفوكادو"), group: .fruit,
             first: LText("Ripe, mashed with a fork.", "ناضج ومهروس بالشوكة."),
             later: LText("Ripe slices to hold.", "شرائح ناضجة يمسكها.")),
        Food(id: "banana", emoji: "🍌", name: LText("Banana", "موز"), group: .fruit,
             first: LText("Ripe and mashed.", "ناضج ومهروس."),
             later: LText("Small soft pieces or long strips.", "قطع صغيرة طرية أو شرائح طويلة.")),
        Food(id: "apple", emoji: "🍎", name: LText("Apple", "تفاح"), group: .fruit,
             first: LText("Peel, cook until soft, purée.", "قشّره واطبخه حتى يطرى واهرسه."),
             later: LText("Cooked soft pieces.", "قطع مطبوخة طرية."),
             care: LText("Raw apple pieces are a choking risk.", "قطع التفاح النيئة خطر اختناق.")),
        Food(id: "pear", emoji: "🍐", name: LText("Pear", "إجاص"), group: .fruit,
             first: LText("Very ripe or cooked, puréed.", "ناضج جدًا أو مطبوخ، ومهروس."),
             later: LText("Very ripe thin slices without skin.", "شرائح رقيقة ناضجة جدًا بلا قشر."),
             care: LText("Cook it if it is still firm.", "اطبخه إن كان لا يزال قاسيًا.")),
        Food(id: "peach", emoji: "🍑", name: LText("Peach or apricot", "دراق أو مشمش"), group: .fruit,
             first: LText("Ripe, without skin and stone, mashed.", "ناضج، بلا قشر ولا نواة، ومهروس."),
             later: LText("Small soft pieces.", "قطع صغيرة طرية.")),
        Food(id: "mango", emoji: "🥭", name: LText("Mango", "مانجا"), group: .fruit,
             first: LText("Ripe and mashed.", "ناضجة ومهروسة."),
             later: LText("Small ripe pieces. It is slippery.", "قطع صغيرة ناضجة. انتبه فهي زلقة.")),
        Food(id: "berries", emoji: "🍓", name: LText("Berries", "توت وفراولة"), group: .fruit,
             first: LText("Wash and mash well.", "اغسلها واهرسها جيدًا."),
             later: LText("Cut into small pieces; squash blueberries flat.", "مقطّعة صغيرة، واسحق حبات التوت."),
             care: LText("Whole berries are a choking risk.", "الحبات الكاملة خطر اختناق.")),
        Food(id: "grapes", emoji: "🍇", name: LText("Grapes", "عنب"), group: .fruit,
             first: LText("Peel, take out seeds and mash. It can also wait.", "قشّره وانزع البذور واهرسه. ويمكن تأجيله."),
             later: LText("Cut lengthwise into quarters, then small pieces.", "اقطع الحبة بالطول إلى أربعة، ثم قطعًا صغيرة."),
             care: LText("Never whole, even for a preschooler.", "لا تقدّمه كاملًا أبدًا، حتى لطفل الروضة.")),
        Food(id: "orange", emoji: "🍊", name: LText("Orange or mandarin", "برتقال أو مندرين"), group: .fruit,
             first: LText("A little of the soft inside, without skin or seeds, mashed.", "القليل من اللب الطري بلا غشاء ولا بذور، مهروسًا."),
             later: LText("Peeled segments in small pieces.", "فصوص مقشرة بقطع صغيرة."),
             care: LText("A little redness around the mouth from the juice is common. Hives elsewhere are not.", "احمرار بسيط حول الفم من العصير شائع. أما الشرى في مكان آخر فليس كذلك.")),
        Food(id: "watermelon", emoji: "🍉", name: LText("Watermelon or melon", "بطيخ أو شمام"), group: .fruit,
             first: LText("Without seeds, mashed.", "بلا بذور، ومهروس."),
             later: LText("Thin soft pieces without seeds.", "قطع رقيقة طرية بلا بذور."),
             care: LText("Not in balls: round pieces are a choking risk.", "ليس على شكل كرات، فالقطع المستديرة خطر اختناق.")),
        Food(id: "kiwi", emoji: "🥝", name: LText("Kiwi", "كيوي"), group: .fruit,
             first: LText("Ripe and mashed.", "ناضج ومهروس."),
             later: LText("Small ripe pieces.", "قطع صغيرة ناضجة.")),

        // Grains
        Food(id: "oats", emoji: "🥣", name: LText("Oats or infant cereal", "شوفان أو حبوب أطفال"), group: .grain, iron: true,
             first: LText("Smooth and runny, mixed with milk feed or water. Iron-fortified cereal is a good start.", "ناعمة وسائلة مع حليبه أو الماء. الحبوب المدعّمة بالحديد بداية جيدة."),
             later: LText("Thicker porridge with soft fruit.", "عصيدة أسمك مع فاكهة طرية."),
             care: LText("Vary the grains, don't rely on rice cereal alone.", "نوّع بين الحبوب ولا تعتمد على حبوب الأرز وحدها.")),
        Food(id: "rice", emoji: "🍚", name: LText("Rice", "أرز"), group: .grain,
             first: LText("Cook very soft and mash.", "اطبخه طريًا جدًا واهرسه."),
             later: LText("Soft rice pressed into small clumps.", "أرز طري مضغوط بكتل صغيرة."),
             care: LText("Offer other grains too: rice can carry more arsenic.", "قدّم حبوبًا أخرى أيضًا، فالأرز قد يحوي زرنيخًا أكثر.")),
        Food(id: "bread", emoji: "🍞", name: LText("Bread", "خبز"), group: .grain, allergen: .wheat,
             first: LText("A little soaked until it falls apart in soup or milk feed.", "القليل منه منقوعًا حتى يذوب في الشوربة أو حليبه."),
             later: LText("Strips of lightly toasted bread.", "شرائح خبز محمّصة قليلًا."),
             care: LText("Soft fresh bread can clump. Skip bread with seeds or nuts.", "الخبز الطازج الطري قد يتكتل. وتجنب الخبز بالبذور أو المكسرات.")),
        Food(id: "pasta", emoji: "🍝", name: LText("Pasta or semolina", "معكرونة أو سميد"), group: .grain, allergen: .wheat,
             first: LText("Cooked very soft and mashed, or smooth semolina porridge.", "مطبوخة طرية جدًا ومهروسة، أو عصيدة سميد ناعمة."),
             later: LText("Soft shapes cut small.", "حبات طرية مقطّعة صغيرة.")),
        Food(id: "bulgur", emoji: "🌾", name: LText("Bulgur or freekeh", "برغل أو فريكة"), group: .grain, allergen: .wheat,
             first: LText("Cook very soft and blend smooth.", "اطبخها طرية جدًا واخلطها ناعمة."),
             later: LText("Soft-cooked in a thick stew, lightly mashed.", "مطبوخة طرية في يخنة سميكة ومهروسة قليلًا."),
             care: LText("Whole cooked grains can be a choking risk: mash them.", "الحبوب الكاملة المطبوخة قد تسبب الاختناق، فاهرسها.")),
        Food(id: "corn", emoji: "🌽", name: LText("Corn", "ذرة"), group: .grain,
             first: LText("Smooth cornmeal porridge.", "عصيدة دقيق ذرة ناعمة."),
             later: LText("Cooked and mashed, or creamed.", "مطبوخة ومهروسة أو كريمية."),
             care: LText("Whole kernels and popcorn are a choking risk.", "الحبات الكاملة والفشار خطر اختناق.")),

        // Dairy
        Food(id: "yogurt", emoji: "🥛", name: LText("Plain yogurt or labneh", "لبن أو لبنة سادة"), group: .dairy, allergen: .milk,
             first: LText("Plain, unsweetened and pasteurized, off a spoon.", "سادة بلا سكر ومبستر، بالملعقة."),
             later: LText("With mashed fruit, or as a dip.", "مع فاكهة مهروسة، أو كغموس."),
             care: LText("Food only: cow's milk as a drink waits until 12 months.", "كطعام فقط: حليب البقر كشراب ينتظر حتى 12 شهرًا.")),
        Food(id: "cheese", emoji: "🧀", name: LText("Cheese", "جبنة"), group: .dairy, allergen: .milk,
             first: LText("A soft, pasteurized, low-salt one, mashed into vegetables.", "نوع طري مبستر قليل الملح، مهروس مع الخضار."),
             later: LText("Grated or in thin slivers.", "مبشورة أو شرائح رقيقة جدًا."),
             care: LText("Cubes and string cheese are a choking risk.", "المكعبات والجبنة الخيطية خطر اختناق.")),
    ]

    // MARK: Before starting

    /// Signs a baby is ready (CDC). Together, at about 6 months.
    static let readiness: [LText] = [
        LText("Sits up alone or with support", "يجلس وحده أو بمساعدة"),
        LText("Controls head and neck", "يتحكم برأسه ورقبته"),
        LText("Opens the mouth when food comes", "يفتح فمه حين يقترب الطعام"),
        LText("Swallows food instead of pushing it out", "يبلع الطعام بدل أن يدفعه للخارج"),
        LText("Brings things to the mouth", "يضع الأشياء في فمه"),
    ]

    // MARK: Not yet

    struct Wait: Identifiable {
        let id: String
        let emoji: String
        let until: LText
        let title: LText
        let why: LText
    }

    static let wait: [Wait] = [
        Wait(id: "honey", emoji: "🍯", until: LText("After 12 months", "بعد 12 شهرًا"), title: LText("Honey, even a little", "العسل، ولو القليل"),
             why: LText("It can cause infant botulism, a serious illness. Not in food, water or on a pacifier.", "قد يسبب التسمم السجقي عند الرضع، وهو مرض خطير. لا في الطعام ولا الماء ولا على اللهاية.")),
        Wait(id: "milk", emoji: "🥛", until: LText("After 12 months", "بعد 12 شهرًا"), title: LText("Cow's milk as a drink", "حليب البقر كشراب"),
             why: LText("Until then, breast milk or formula. Plain yogurt and cheese are fine earlier.", "حتى ذلك الحين حليب الأم أو الصناعي. واللبن والجبنة السادة مناسبان قبل ذلك.")),
        Wait(id: "juice", emoji: "🧃", until: LText("After 12 months", "بعد 12 شهرًا"), title: LText("Juice", "العصير"),
             why: LText("Whole fruit, mashed or soft, is better at any age.", "الفاكهة نفسها، مهروسة أو طرية، أفضل في كل عمر.")),
        Wait(id: "sugar", emoji: "🍬", until: LText("After 24 months", "بعد 24 شهرًا"), title: LText("Added sugar", "السكر المضاف"),
             why: LText("Sweets, sweet drinks, cookies and flavored yogurt.", "الحلويات والمشروبات المحلاة والبسكويت واللبن المنكّه.")),
        Wait(id: "salt", emoji: "🧂", until: LText("Keep it low", "أقل ما يمكن"), title: LText("Salty food", "الطعام المالح"),
             why: LText("Processed meat, chips, many canned and ready meals. Take the baby's share out before you salt.", "اللحوم المصنّعة والشيبس وكثير من المعلبات والوجبات الجاهزة. خذ حصة طفلك قبل إضافة الملح.")),
        Wait(id: "raw", emoji: "🐄", until: LText("Avoid", "تجنّبه"), title: LText("Unpasteurized milk, cheese or juice", "حليب أو جبنة أو عصير غير مبستر"),
             why: LText("They can carry germs that make a baby very sick.", "قد تحمل جراثيم تمرض الطفل بشدة.")),
        Wait(id: "choke", emoji: "🍿", until: LText("After 4 years", "بعد 4 سنوات"), title: LText("Foods that choke", "أطعمة تسبب الاختناق"),
             why: LText("Whole nuts and seeds, popcorn, whole grapes, raw carrot or apple pieces, hard or sticky candy, sausage rounds, spoonfuls of nut butter.",
                        "المكسرات والبذور الكاملة، الفشار، العنب الكامل، قطع الجزر أو التفاح النيئة، الحلوى القاسية أو اللزجة، حلقات النقانق، وملعقة من زبدة المكسرات.")),
    ]

    static let mealtime: [LText] = [
        LText("Sitting upright, in a high chair, and never alone.", "جالسًا بظهر مستقيم في كرسي الطعام، ولا تتركه وحده."),
        LText("Follow the baby: a turned head means enough.", "اتبع طفلك: إذا أدار رأسه فقد اكتفى."),
        LText("Gagging is loud and part of learning. Choking is quiet: the baby can't cry or cough. Learn what to do before you start.",
              "الغصّة صوتها عالٍ وهي جزء من التعلم. أما الاختناق فصامت: لا يستطيع الطفل البكاء أو السعال. تعلّم ماذا تفعل قبل أن تبدأ."),
        LText("Milk stays the main food through the first year.", "يبقى الحليب الغذاء الأساسي طوال السنة الأولى."),
    ]

    static let source = LText("Sources: CDC infant and toddler nutrition, AAP (healthychildren.org), NIAID peanut guidelines (2017), WHO complementary feeding guideline (2023). General information, not medical advice for your baby.",
                              "المصادر: تغذية الرضع لدى CDC، والأكاديمية الأمريكية لطب الأطفال، وإرشادات NIAID للفول السوداني (2017)، ودليل منظمة الصحة العالمية للتغذية التكميلية (2023). معلومات عامة وليست نصيحة طبية لطفلك.")
}
