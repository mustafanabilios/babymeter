import Testing
@testable import BabyMeterBabyGrowthAndMilestoneTracker

struct UserFacingLabelTests {
    private func isSuspicious(_ value: String) -> Bool {
        let dottedKey = value.range(
            of: #"^[a-z][a-z0-9_-]*(\.[a-z][a-zA-Z0-9_-]*)+$"#,
            options: .regularExpression
        ) != nil
        return dottedKey || value.contains("_")
    }

    @Test func resolvesRequiredLabels() {
        #expect(UserFacingLabel.resolve("activity.age.newborn") == "Newborn")
        #expect(UserFacingLabel.resolve("activity.domain.fineMotor") == "Fine motor")
        #expect(UserFacingLabel.resolve("activity.filter.all") == "All activities")
        #expect(UserFacingLabel.resolve("ask.context.age") == "Baby’s age")
        #expect(UserFacingLabel.resolve("ask.context.recentMilestones") == "Recent milestones")
        #expect(UserFacingLabel.resolve("milestone.status.comingUp") == "Coming up")
        #expect(UserFacingLabel.resolve("unknown.key.example") == "Example")
    }

    @Test func safelyHumanizesOnlyFinalKeyComponent() {
        #expect(UserFacingLabel.resolve("missing.someThing-new_value") == "Some Thing new value")
        #expect(UserFacingLabel.resolve("", context: "safe fallback") == "Safe fallback")
        #expect(UserFacingLabel.resolve("missing.key", fallback: "other.raw_key") == "Key")
    }

    @Test func representativeActivityAndAskLabelsNeverExposeKeys() {
        for activity in ActivityCatalog.all {
            #expect(!isSuspicious(activity.title))
            #expect(!isSuspicious(activity.summary))
        }
        for domain in DevelopmentalDomain.allCases {
            #expect(!isSuspicious(domain.title))
        }
        for category in ContextCategory.allCases {
            #expect(!isSuspicious(category.title))
        }
    }
}
