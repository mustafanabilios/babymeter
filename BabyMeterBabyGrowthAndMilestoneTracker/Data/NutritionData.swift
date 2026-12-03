import Foundation

struct NutritionGuideline: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
}

struct AgeValueRow: Identifiable {
    let id = UUID()
    let ageLabel: String
    let value: String
}

enum NutritionData {
    static let weaningGuidelines: [NutritionGuideline] = [
        .init(title: "Exclusive breastfeeding", detail: "For the first 6 months of life, breast milk alone meets baby's needs."),
        .init(title: "Start complementary foods at 6 months", detail: "Introduce solids while continuing breastfeeding — digestion matures and mineral stores like iron and zinc start to decline around this age."),
        .init(title: "Keep breastfeeding on demand", detail: "Continue frequent, on-demand breastfeeding until 12–24 months of age."),
        .init(title: "One new food at a time", detail: "Introduce foods one at a time, at weekly intervals, starting small and increasing gradually."),
        .init(title: "Build up texture gradually", detail: "Start with pureed and mashed foods, then semisolid, moving toward family foods by around 12 months."),
        .init(title: "No pressure, ever", detail: "Feed slowly and never force. Spitting and refusal are normal — try different combinations and presentations."),
        .init(title: "Frequency", detail: "2–3 times a day starting at 6–8 months, increasing gradually as baby grows."),
        .init(title: "Feeding during illness", detail: "Offer more fluids and favorite, soft foods, then increase intake again after recovery.")
    ]

    static let introductionOrder: [String] = [
        "Cereals & pureed rice",
        "Vegetable soups & fruits",
        "Strained meats & fish",
        "Egg yolk (introduced last)"
    ]

    static let limitList: [String] = [
        "Puddings & desserts",
        "Phytate-rich foods (can reduce mineral absorption)",
        "Juice — no more than 240 ml/day"
    ]

    static let avoidList: [String] = [
        "Canned foods",
        "Added salt and spices",
        "Whole cow's milk before 1 year (yogurt & cheese are fine from 6 months)",
        "Skimmed milk before 2 years",
        "Excess sugary drinks",
        "Choking hazards — nuts, grapes, raw carrots",
        "Introducing allergenic foods carelessly (e.g. egg white) — go one at a time and watch for reaction"
    ]

    static let caloricRequirements: [AgeValueRow] = [
        .init(ageLabel: "Under 6 months", value: "115 kcal/kg/day"),
        .init(ageLabel: "6 months – 1 year", value: "105 kcal/kg/day"),
        .init(ageLabel: "1–3 years", value: "100 kcal/kg/day"),
        .init(ageLabel: "4–6 years", value: "90 kcal/kg/day"),
        .init(ageLabel: "7–9 years", value: "80 kcal/kg/day"),
        .init(ageLabel: "10–12 years", value: "70 kcal/kg/day")
    ]

    static let proteinRequirements: [AgeValueRow] = [
        .init(ageLabel: "Under 1 year", value: "2.5 g/kg/day"),
        .init(ageLabel: "1–5 years", value: "2.0 g/kg/day"),
        .init(ageLabel: "6–10 years", value: "1.5 g/kg/day"),
        .init(ageLabel: "11–14 years", value: "1.0 g/kg/day")
    ]

    static let waterRequirements: [AgeValueRow] = [
        .init(ageLabel: "Under 1 year", value: "150 ml/kg/day"),
        .init(ageLabel: "1–3 years", value: "125 ml/kg/day"),
        .init(ageLabel: "4–6 years", value: "100 ml/kg/day"),
        .init(ageLabel: "7–12 years", value: "75 ml/kg/day")
    ]

    static let commonWeaningNotes: [String] = [
        "New foods (like eggs) can sometimes trigger an allergic reaction — introduce one at a time.",
        "Very abrupt, starch-heavy weaning can affect protein/calorie balance.",
        "Colic can sometimes follow excess sugary fluids or overly early weaning.",
        "Contaminated foods are the usual cause of weaning-related tummy troubles — food safety matters.",
        "Excess carbohydrates plus bottle feeding are linked to dental cavities.",
        "Delaying weaning too long can make it harder to meet iron and vitamin D needs."
    ]
}
