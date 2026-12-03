import Testing
@testable import BabyMeterBabyGrowthAndMilestoneTracker

@Suite("Home navigation and presentation")
struct HomeNavigationTests {
    @Test("Primary navigation contains exactly three destinations")
    func threePrimaryTabs() {
        #expect(MainTab.allCases.map(\.rawValue) == ["Home", "Timeline", "You & Baby"])
    }

    @Test("Coming Next promotes the next milestone after completion")
    func carouselReplacement() {
        let milestones = (0..<4).map { index in
            Milestone(
                id: "m\(index)",
                domain: .grossMotor,
                ageLabel: "\(index + 6) months",
                ageMonths: Double(index + 6),
                description: "Milestone \(index)",
                explanation: "Grounded test milestone"
            )
        }
        let original = milestones.map { MilestoneProgressItem(milestone: $0, status: .upcoming) }
        #expect(HomeContentLogic.comingNext(from: original).map(\.id) == ["m0", "m1", "m2"])

        let completed = [MilestoneProgressItem(milestone: milestones[0], status: .achieved(.now))] + original.dropFirst()
        #expect(HomeContentLogic.comingNext(from: completed).map(\.id) == ["m1", "m2", "m3"])
    }

    @Test("Memory states are explicit and bounded")
    func memoryStates() {
        #expect(HomeContentLogic.memoryState(count: 0) == .empty)
        #expect(HomeContentLogic.memoryState(count: 1) == .single)
        #expect(HomeContentLogic.memoryState(count: 2) == .pair)
        #expect(HomeContentLogic.memoryState(count: 20) == .pair)
    }

    @Test("Ask OSA retains the existing Ask destination")
    func askOSARoute() {
        #expect(HomeEntryRoute.askOSA.usesExistingAskNurse)
    }
}
