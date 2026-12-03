import Foundation

/// Bundled, structured milestone dataset (source: Nelson Essentials of Pediatrics).
/// This is the single source of truth for milestone content across the app —
/// nothing in the UI or "Ask the Nurse" should invent numbers outside this table.
enum MilestoneSeedData {
    static let all: [Milestone] = [
        // Gross Motor
        .init(id: "gm_0_5", domain: .grossMotor, ageLabel: "2 weeks", ageMonths: 0.5, description: "Moves head side to side", explanation: "Newborns begin turning their head from side to side while lying down, an early sign of neck strength building."),
        .init(id: "gm_2", domain: .grossMotor, ageLabel: "2 months", ageMonths: 2, description: "Lifts shoulder while lying on tummy", explanation: "Tummy time helps babies build the shoulder and neck strength they'll need for rolling and crawling later."),
        .init(id: "gm_3", domain: .grossMotor, ageLabel: "3 months", ageMonths: 3, description: "Good head support, no head lag", explanation: "By 3 months most babies can hold their head steady without it flopping back when pulled to sit."),
        .init(id: "gm_4", domain: .grossMotor, ageLabel: "4 months", ageMonths: 4, description: "Lifts up on hands; rolls front to back", explanation: "Pushing up during tummy time and rolling are big steps toward independent movement."),
        .init(id: "gm_5", domain: .grossMotor, ageLabel: "5 months", ageMonths: 5, description: "Sits with support", explanation: "With a little help balancing, babies around this age can sit upright for short stretches."),
        .init(id: "gm_6", domain: .grossMotor, ageLabel: "6 months", ageMonths: 6, description: "Sits alone", explanation: "Core strength has usually developed enough for baby to sit steadily without support."),
        .init(id: "gm_9", domain: .grossMotor, ageLabel: "9 months", ageMonths: 9, description: "Pulls to stand; crawling; gets into sitting position", explanation: "Babies start exploring the world on the move, pulling up on furniture and crawling toward what interests them."),
        .init(id: "gm_10", domain: .grossMotor, ageLabel: "10 months", ageMonths: 10, description: "Stands with support", explanation: "Holding onto furniture or hands, baby practices bearing weight on their legs."),
        .init(id: "gm_12", domain: .grossMotor, ageLabel: "12 months", ageMonths: 12, description: "Walks alone; stoops and stands back up", explanation: "First independent steps usually arrive around the first birthday, though the range is wide."),
        .init(id: "gm_15", domain: .grossMotor, ageLabel: "15 months", ageMonths: 15, description: "Walks backward", explanation: "Confidence with walking grows enough to try moving in new directions."),
        .init(id: "gm_16", domain: .grossMotor, ageLabel: "16 months", ageMonths: 16, description: "Runs", explanation: "Balance and leg strength come together for a first wobbly run."),
        .init(id: "gm_18", domain: .grossMotor, ageLabel: "18 months", ageMonths: 18, description: "Runs well; kicks a ball; climbs stairs holding on", explanation: "Coordination is improving quickly — kicking, climbing, and running all show up around this age."),
        .init(id: "gm_24", domain: .grossMotor, ageLabel: "2 years", ageMonths: 24, description: "Walks up and down stairs; throws overhand", explanation: "Two-year-olds typically manage stairs one step at a time, often still holding a rail."),
        .init(id: "gm_36", domain: .grossMotor, ageLabel: "3 years", ageMonths: 36, description: "Alternates feet on stairs; broad jumps; rides a tricycle", explanation: "Balance and coordination mature enough for pedaling and alternating-foot stair climbing."),
        .init(id: "gm_48", domain: .grossMotor, ageLabel: "4 years", ageMonths: 48, description: "Balances well on each foot; hops on one foot", explanation: "Single-leg balance is a helpful marker of gross motor maturity around this age."),
        .init(id: "gm_60", domain: .grossMotor, ageLabel: "5 years", ageMonths: 60, description: "Skips; walks heel-to-toe", explanation: "More complex movement patterns like skipping show off coordinated timing between both sides of the body."),
        .init(id: "gm_72", domain: .grossMotor, ageLabel: "6 years", ageMonths: 72, description: "Balances on each foot for 6 seconds", explanation: "Sustained single-leg balance reflects continued gross motor refinement heading into school age."),

        // Fine Motor
        .init(id: "fm_3", domain: .fineMotor, ageLabel: "3 months", ageMonths: 3, description: "Grasps a rattle; tracks objects past midline", explanation: "Hand-eye coordination is emerging — baby can follow and grab at nearby objects."),
        .init(id: "fm_4", domain: .fineMotor, ageLabel: "4 months", ageMonths: 4, description: "Reaches for objects", explanation: "Reaching shows baby is connecting what they see with what they can do with their hands."),
        .init(id: "fm_5", domain: .fineMotor, ageLabel: "5 months", ageMonths: 5, description: "Transfers an object hand to hand", explanation: "Passing a toy between hands is an early sign of bilateral coordination."),
        .init(id: "fm_9", domain: .fineMotor, ageLabel: "9 months", ageMonths: 9, description: "Starting pincer grasp; bangs two blocks together", explanation: "The thumb-and-finger pincer grasp is a key precursor to self-feeding and later writing."),
        .init(id: "fm_12", domain: .fineMotor, ageLabel: "12 months", ageMonths: 12, description: "Puts a block in a cup", explanation: "Simple container play shows growing precision and hand control."),
        .init(id: "fm_15", domain: .fineMotor, ageLabel: "15 months", ageMonths: 15, description: "Scribbles; stacks two blocks", explanation: "Early scribbling and stacking build the fine motor foundation for later drawing."),
        .init(id: "fm_18", domain: .fineMotor, ageLabel: "18 months", ageMonths: 18, description: "Stacks four blocks", explanation: "Taller towers mean steadier hands and more patience with small tasks."),
        .init(id: "fm_24", domain: .fineMotor, ageLabel: "2 years", ageMonths: 24, description: "Stacks six blocks; copies a vertical line", explanation: "Copying simple lines is an early pre-writing skill."),
        .init(id: "fm_36", domain: .fineMotor, ageLabel: "3 years", ageMonths: 36, description: "Stacks eight blocks; wiggles thumb; copies a circle", explanation: "Circle-copying and thumb isolation both reflect finer hand control."),
        .init(id: "fm_48", domain: .fineMotor, ageLabel: "4 years", ageMonths: 48, description: "Copies a cross/plus shape; draws a person with three parts", explanation: "Drawing a simple person shows planning and coordination coming together."),
        .init(id: "fm_60", domain: .fineMotor, ageLabel: "5 years", ageMonths: 60, description: "Copies a square", explanation: "Squares require more precise corners and lines than circles or crosses."),
        .init(id: "fm_72", domain: .fineMotor, ageLabel: "6 years", ageMonths: 72, description: "Copies a triangle; draws a person with six parts", explanation: "Triangle-copying and detailed figure drawing are typical of school-readiness fine motor skills."),

        // Personal-Social
        .init(id: "so_1", domain: .social, ageLabel: "1 month", ageMonths: 1, description: "Angle smile", explanation: "An early, often reflexive smile that appears before the more intentional social smile."),
        .init(id: "so_2", domain: .social, ageLabel: "2 months", ageMonths: 2, description: "Social smile — smiles responsively", explanation: "This is a lovely early milestone: baby smiles back at faces and voices on purpose."),
        .init(id: "so_4", domain: .social, ageLabel: "4 months", ageMonths: 4, description: "Recognizes mother; begins reaching toward toys", explanation: "Recognition of a caregiver's face and voice shows growing social awareness."),
        .init(id: "so_6", domain: .social, ageLabel: "6 months", ageMonths: 6, description: "Imitates; feeds self; holds bottle; plays pat-a-cake", explanation: "Imitation games like pat-a-cake are both social and motor milestones rolled into one."),
        .init(id: "so_9", domain: .social, ageLabel: "9 months", ageMonths: 9, description: "Recognizes father; responds to name; waves bye-bye", explanation: "Responding to their own name and waving are key early social communication skills."),
        .init(id: "so_15", domain: .social, ageLabel: "15 months", ageMonths: 15, description: "Drinks from a cup; helps with simple housework", explanation: "Small helpful tasks show growing independence and imitation of daily routines."),
        .init(id: "so_18", domain: .social, ageLabel: "18 months", ageMonths: 18, description: "Points to 3 body parts; removes a garment; \"feeds\" a doll", explanation: "Pretend play like feeding a doll is an early sign of imagination and empathy."),
        .init(id: "so_24", domain: .social, ageLabel: "2 years", ageMonths: 24, description: "Washes and dries hands; brushes teeth; puts on clothes", explanation: "Self-care routines become more independent, even if still messy."),
        .init(id: "so_36", domain: .social, ageLabel: "3 years", ageMonths: 36, description: "Uses a spoon well, spilling little; puts on a T-shirt", explanation: "Fine motor and self-care skills combine for more independent mealtimes and dressing."),
        .init(id: "so_48", domain: .social, ageLabel: "4 years", ageMonths: 48, description: "Brushes teeth and dresses without help", explanation: "Full independence with everyday routines is typical heading toward school age."),

        // Language
        .init(id: "la_0_5", domain: .language, ageLabel: "2 weeks", ageMonths: 0.5, description: "Alerts to a bell or sudden sound", explanation: "Even very young babies show a startle or attention response to sound."),
        .init(id: "la_2", domain: .language, ageLabel: "2 months", ageMonths: 2, description: "Cooing; searches for sound with eyes", explanation: "Cooing is the earliest form of vocal play, and searching for sound shows developing hearing-to-vision coordination."),
        .init(id: "la_4", domain: .language, ageLabel: "4 months", ageMonths: 4, description: "Laughs and squeals", explanation: "Laughter is an exciting early communication and social milestone."),
        .init(id: "la_6", domain: .language, ageLabel: "6 months", ageMonths: 6, description: "Babbles", explanation: "Repeated syllable sounds like \"ba-ba\" are the building blocks of first words."),
        .init(id: "la_9", domain: .language, ageLabel: "9 months", ageMonths: 9, description: "Says \"mama\"/\"dada\" nonspecifically; two-syllable sounds", explanation: "These sounds usually come before baby links them to a specific person."),
        .init(id: "la_12", domain: .language, ageLabel: "12 months", ageMonths: 12, description: "Says \"mama\"/\"dada\" specifically; says 1–3 words", explanation: "First true words with clear meaning are a wonderful milestone around the first birthday."),
        .init(id: "la_15", domain: .language, ageLabel: "15 months", ageMonths: 15, description: "Says three to six words; follows one-step commands", explanation: "Vocabulary and simple instruction-following grow together."),
        .init(id: "la_18", domain: .language, ageLabel: "18 months", ageMonths: 18, description: "Says at least six words", explanation: "Word count keeps climbing, though the range among toddlers is wide and normal."),
        .init(id: "la_24", domain: .language, ageLabel: "2 years", ageMonths: 24, description: "Puts two words together; says 3-word phrases; two-step commands", explanation: "Combining words into short phrases is a big leap toward real sentences."),
        .init(id: "la_36", domain: .language, ageLabel: "3 years", ageMonths: 36, description: "Speech ~75% understandable to a stranger; says 3-word sentences; says name & age", explanation: "By age 3, most of what a child says can be understood by people outside the family."),
        .init(id: "la_48", domain: .language, ageLabel: "4 years", ageMonths: 48, description: "Names colors; understands adjectives", explanation: "Descriptive language and color names typically emerge around this age."),
        .init(id: "la_60", domain: .language, ageLabel: "5 years", ageMonths: 60, description: "Counts; understands opposites; complex sentences", explanation: "Grammar becomes noticeably more sophisticated, with modifiers and prepositions."),
        .init(id: "la_72", domain: .language, ageLabel: "6 years", ageMonths: 72, description: "Defines words; begins to understand left/right", explanation: "Language abstraction, like defining words, is a hallmark of school-age development."),

        // Hearing
        .init(id: "he_0", domain: .hearing, ageLabel: "Birth", ageMonths: 0, description: "Hearing is physiologically muffled by fluid in the middle ear", explanation: "This is completely normal right after birth and clears up quickly."),
        .init(id: "he_0_5", domain: .hearing, ageLabel: "2 weeks", ageMonths: 0.5, description: "Good hearing — responds to noise with a startle (Moro) reflex", explanation: "By two weeks, hearing is well-established and sudden sounds trigger a startle response."),
        .init(id: "he_3_5", domain: .hearing, ageLabel: "3–4 months", ageMonths: 3.5, description: "Responds to sound by pausing movement", explanation: "Babies begin to briefly \"freeze\" and pay attention when they hear a sound."),
        .init(id: "he_5_5", domain: .hearing, ageLabel: "5–6 months", ageMonths: 5.5, description: "Turns head toward sound", explanation: "Localizing where a sound is coming from is a nice sign of hearing and neck coordination working together."),

        // Vision
        .init(id: "vi_1", domain: .vision, ageLabel: "1 month", ageMonths: 1, description: "No steady fixation yet — the macula is still developing", explanation: "It's completely normal for a one-month-old's gaze to still look a little unfocused."),
        .init(id: "vi_2", domain: .vision, ageLabel: "2 months", ageMonths: 2, description: "Fixes on steady objects", explanation: "Baby can now hold their gaze on something that isn't moving."),
        .init(id: "vi_3", domain: .vision, ageLabel: "3 months", ageMonths: 3, description: "Fixes on a slowly moving object", explanation: "Tracking slow movement is an important step before following faster motion."),
        .init(id: "vi_7", domain: .vision, ageLabel: "7 months", ageMonths: 7, description: "Follows a rapidly moving object", explanation: "Fast visual tracking shows the visual system continuing to mature nicely.")
    ]

    static func milestone(for id: String) -> Milestone? {
        all.first { $0.id == id }
    }

    /// Milestones already in-range for the baby's current age, per domain (most recent first).
    static func currentlyInRange(ageMonths: Double, windowMonths: Double = 2.0) -> [Milestone] {
        all.filter { $0.ageMonths <= ageMonths && $0.ageMonths >= ageMonths - windowMonths }
            .sorted { $0.ageMonths > $1.ageMonths }
    }

    /// The next upcoming milestones on the horizon.
    static func comingUp(ageMonths: Double, limit: Int = 4) -> [Milestone] {
        Array(all.filter { $0.ageMonths > ageMonths }.sorted { $0.ageMonths < $1.ageMonths }.prefix(limit))
    }

    /// Milestones considered meaningfully overdue for the baby's current age (gentle red-flag candidates).
    static func overdue(ageMonths: Double, achievedIds: Set<String>, overdueThresholdMonths: Double = 3.0) -> [Milestone] {
        all.filter {
            !achievedIds.contains($0.id) &&
            ageMonths - $0.ageMonths >= overdueThresholdMonths
        }
        .sorted { $0.ageMonths < $1.ageMonths }
    }
}
