// Tests/DoctorLimitTextTests.swift — sodium lines on the recipe sheet and the portion sheet.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct DoctorLimitTextTests {
    @Test func portionSodiumLineShowsOnlyOver40Percent() {
        #expect(PlanText.portionSodiumNotice(sodiumMg: 675, limitMg: 1_500)
            == "Uses about 45% of your sodium limit")
        #expect(PlanText.portionSodiumNotice(sodiumMg: 660, limitMg: 1_500)
            == "Uses about 44% of your sodium limit")
        // Exactly 40% and under show nothing.
        #expect(PlanText.portionSodiumNotice(sodiumMg: 600, limitMg: 1_500) == nil)
        #expect(PlanText.portionSodiumNotice(sodiumMg: 200, limitMg: 1_500) == nil)
        // Over the whole limit still reads as a share.
        #expect(PlanText.portionSodiumNotice(sodiumMg: 1_800, limitMg: 1_500)
            == "Uses about 120% of your sodium limit")
    }

    @Test func portionSodiumLineNeedsAKnownValueAndLimit() {
        #expect(PlanText.portionSodiumNotice(sodiumMg: nil, limitMg: 1_500) == nil)
        #expect(PlanText.portionSodiumNotice(sodiumMg: 800, limitMg: nil) == nil)
        #expect(PlanText.portionSodiumNotice(sodiumMg: 800, limitMg: 0) == nil)
        #expect(PlanText.portionSodiumNotice(sodiumMg: 0, limitMg: 1_500) == nil)
    }

    @Test func recipeSheetSodiumLineShowsOnlyOverTheDayLimit() {
        #expect(PlanText.sodiumOverLimitNotice(daySodiumMg: 1_501, limitMg: 1_500)
            == "Higher in sodium than your limit.")
        #expect(PlanText.sodiumOverLimitNotice(daySodiumMg: 1_500, limitMg: 1_500) == nil)
        #expect(PlanText.sodiumOverLimitNotice(daySodiumMg: 900, limitMg: 1_500) == nil)
        #expect(PlanText.sodiumOverLimitNotice(daySodiumMg: 2_000, limitMg: nil) == nil)
        #expect(PlanText.sodiumOverLimitNotice(daySodiumMg: 2_000, limitMg: 0) == nil)
    }

    @Test func sodiumCopyIsInVoice() {
        let texts = [
            PlanText.sodiumOverLimitLine,
            PlanText.portionSodiumNotice(sodiumMg: 675, limitMg: 1_500) ?? ""
        ]
        for text in texts {
            #expect(!text.isEmpty)
            #expect(!text.contains("—"))
            let lower = text.lowercased()
            #expect(!lower.contains("error"))
            #expect(!lower.contains("invalid"))
            #expect(!lower.contains("failed"))
        }
    }
}
