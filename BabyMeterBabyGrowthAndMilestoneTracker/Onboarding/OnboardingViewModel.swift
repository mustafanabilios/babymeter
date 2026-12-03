import Foundation
import SwiftData
import Observation

enum OnboardingStep: Int, CaseIterable {
    case welcome, babyBasics, birthHistory, measurements, feedingHistory, paywall
}

@Observable
final class OnboardingViewModel {
    var step: OnboardingStep = .welcome

    // Baby basics
    var name: String = ""
    var sex: String = "female"
    var dateOfBirth: Date = .now

    // Birth & health history
    var wasHospitalized = false
    var hospitalizationNotes: String = ""
    var hasDiagnosedCondition = false
    var diagnosedConditionNotes: String = ""
    var gestationalAgeWeeks: String = ""

    // Measurements
    var birthWeightKg: String = ""
    var birthLengthCm: String = ""
    var birthHeadCircCm: String = ""

    // Feeding & family history
    var feedingMethod: String = "breastfed"
    var familyHistoryNotes: String = ""

    var progress: Double {
        Double(step.rawValue) / Double(OnboardingStep.allCases.count - 1)
    }

    func advance() {
        guard let next = OnboardingStep(rawValue: step.rawValue + 1) else { return }
        step = next
    }

    func goBack() {
        guard let previous = OnboardingStep(rawValue: step.rawValue - 1) else { return }
        step = previous
    }

    var canAdvanceFromBabyBasics: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @discardableResult
    func createBaby(in context: ModelContext) -> Baby {
        let baby = Baby(name: name.trimmingCharacters(in: .whitespacesAndNewlines), sex: sex, dateOfBirth: dateOfBirth)
        baby.wasHospitalized = wasHospitalized
        baby.hospitalizationNotes = hospitalizationNotes.isEmpty ? nil : hospitalizationNotes
        baby.hasDiagnosedCondition = hasDiagnosedCondition
        baby.diagnosedConditionNotes = diagnosedConditionNotes.isEmpty ? nil : diagnosedConditionNotes
        baby.gestationalAgeWeeks = Int(gestationalAgeWeeks)
        baby.birthWeightKg = Double(birthWeightKg)
        baby.birthLengthCm = Double(birthLengthCm)
        baby.birthHeadCircCm = Double(birthHeadCircCm)
        baby.feedingMethod = feedingMethod
        baby.familyHistoryNotes = familyHistoryNotes.isEmpty ? nil : familyHistoryNotes
        context.insert(baby)
        return baby
    }
}
