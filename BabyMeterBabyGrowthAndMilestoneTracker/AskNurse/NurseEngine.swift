import Foundation

/// Grounds every answer in the bundled dataset (§7). This is a templating layer,
/// never a free-form generator of new medical facts.
enum NurseEngine {

    private static let domainKeywords: [Milestone.Domain: [String]] = [
        .grossMotor: ["crawl", "walk", "sit", "stand", "roll", "run", "jump", "climb", "motor", "move", "balance"],
        .fineMotor: ["grasp", "pinch", "draw", "block", "hold", "hand", "finger", "scribble", "stack", "grip"],
        .social: ["smile", "wave", "play", "social", "imitate", "recognize", "bye", "dress", "brush teeth"],
        .language: ["talk", "speak", "word", "babble", "say", "language", "sound", "vocabulary", "sentence"],
        .hearing: ["hear", "hearing", "ear", "noise", "sound"],
        .vision: ["see", "eye", "look", "vision", "watch", "track", "focus"]
    ]

    private static let declineKeywords = [
        "medication", "dose", "dosage", "fever", "sick", "illness", "symptom",
        "rash", "vomit", "diarrhea", "urgent", "emergency", "pain", "bleeding", "medicine"
    ]

    private static let growthKeywords = ["weight", "height", "length", "grow", "percentile", "head circumference", "heavy", "tall"]
    private static let teethingKeywords = ["tooth", "teeth", "teething"]
    private static let nutritionKeywords = ["feed", "eat", "food", "milk", "weaning", "formula", "breastfe", "solid"]

    struct Reply {
        let answer: String
        let domain: String?
    }

    static func suggestedQuestions(ageMonths: Double, babyName: String) -> [String] {
        if ageMonths < 6 {
            return [
                "When will \(babyName) start smiling?",
                "Should \(babyName) be lifting their head by now?",
                "When do babies start hearing well?"
            ]
        } else if ageMonths < 12 {
            return [
                "Should \(babyName) be crawling by now?",
                "When do babies usually say their first word?",
                "When should a first tooth come in?"
            ]
        } else {
            return [
                "Should \(babyName) be walking by now?",
                "How many words should \(babyName) be saying?",
                "When can I start giving whole milk?"
            ]
        }
    }

    static func answer(for question: String, babyName: String, ageMonths: Double) -> Reply {
        let lower = question.lowercased()

        if declineKeywords.contains(where: lower.contains) {
            return Reply(
                answer: "That sounds like something best answered by \(babyName)'s pediatrician, especially anything about symptoms or medication. If you're worried, it's always okay to reach out to them directly.",
                domain: nil
            )
        }

        if teethingKeywords.contains(where: lower.contains) {
            return teethingReply(babyName: babyName, ageMonths: ageMonths)
        }
        if nutritionKeywords.contains(where: lower.contains) {
            return nutritionReply(babyName: babyName, ageMonths: ageMonths)
        }
        if growthKeywords.contains(where: lower.contains) {
            return growthReply(babyName: babyName, ageMonths: ageMonths)
        }

        for (domain, keywords) in domainKeywords where keywords.contains(where: lower.contains) {
            return milestoneReply(domain: domain, babyName: babyName, ageMonths: ageMonths)
        }

        return Reply(
            answer: "I'm not quite sure which part of \(babyName)'s development that question is about. Try asking about movement, talking, smiling, growth, teething, or feeding — I can ground my answer in trusted milestone data for those.",
            domain: nil
        )
    }

    private static func milestoneReply(domain: Milestone.Domain, babyName: String, ageMonths: Double) -> Reply {
        let inDomain = MilestoneSeedData.all.filter { $0.domain == domain }.sorted { $0.ageMonths < $1.ageMonths }
        let reached = inDomain.last { $0.ageMonths <= ageMonths }
        let next = inDomain.first { $0.ageMonths > ageMonths }

        var lines: [String] = []
        if let reached {
            lines.append("Around \(reached.ageLabel), babies typically \(reached.description.lowercased()). \(babyName) is at an age where this usually falls in range.")
        }
        if let next {
            lines.append("The next thing to look forward to is usually around \(next.ageLabel): \(next.description.lowercased()).")
        }
        if lines.isEmpty {
            lines.append("At \(babyName)'s current age, this area of development varies a lot from baby to baby.")
        }
        lines.append("This isn't a diagnosis — if you're worried, it's always okay to check with your pediatrician.")
        return Reply(answer: lines.joined(separator: " "), domain: domain.rawValue)
    }

    private static func growthReply(babyName: String, ageMonths: Double) -> Reply {
        let weight = String(format: "%.1f kg", GrowthNorms.expectedWeightKg(ageMonths: ageMonths))
        let length = String(format: "%.0f cm", GrowthNorms.expectedLengthCm(ageMonths: ageMonths))
        let answer = "At \(babyName)'s age, a typical reference weight is around \(weight) and a typical reference length is around \(length) — but healthy babies vary quite a bit around these numbers. Logging \(babyName)'s measurements in the Log tab will show their own trend line. This isn't a diagnosis — if you're worried, it's always okay to check with your pediatrician."
        return Reply(answer: answer, domain: "growth")
    }

    private static func teethingReply(babyName: String, ageMonths: Double) -> Reply {
        var answer: String
        if ageMonths < 6 {
            answer = "Teething usually starts around 6 months, so there's no rush yet for \(babyName). The lower central incisors are typically first."
        } else if ageMonths <= Double(TeethingData.delayedTeethingThresholdMonths) {
            answer = "Teething typically starts around 6 months, with the first tooth usually a lower central incisor. Every baby's timeline looks a little different."
        } else {
            answer = "Most babies have at least one tooth by 13 months, though the most common reason for a later start is simply normal variation. If nothing has erupted yet, it's a reasonable thing to mention at \(babyName)'s next checkup — not urgent, just worth a note."
        }
        answer += " Fussiness, drooling, or a slight temperature aren't reliably caused by teething itself. This isn't a diagnosis — if you're worried, it's always okay to check with your pediatrician."
        return Reply(answer: answer, domain: "teething")
    }

    private static func nutritionReply(babyName: String, ageMonths: Double) -> Reply {
        var answer: String
        if ageMonths < 6 {
            answer = "Exclusive breastfeeding (or formula) is typically recommended for the first 6 months — \(babyName) doesn't need solids just yet."
        } else if ageMonths < 12 {
            answer = "From 6 months, complementary foods are usually introduced alongside continued breastfeeding — starting with pureed cereals and vegetables, then moving toward mashed and finally family foods by around 12 months. Introduce one new food at a time and watch for reactions."
        } else {
            answer = "By now family foods with varied textures are usually well underway, while breastfeeding or formula can continue as long as you both like. Whole cow's milk is generally fine from 1 year."
        }
        answer += " This isn't a diagnosis — if you're worried, it's always okay to check with your pediatrician."
        return Reply(answer: answer, domain: "nutrition")
    }
}
