// Tests/SharedFoodTextTests.swift — shared foods copy, source lines and the one-time opt-in question.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct SharedFoodTextTests {
    private func food(
        id: String = "barcode:0012000161155", name: String = "Oat bar",
        source: FoodSource? = nil
    ) -> Food {
        Food(
            id: id, name: name, brand: "Oats Co",
            per100g: Nutrients(kcal: 250, protein: 10, carbs: 30, fat: 12),
            portions: [FoodPortion(label: "1 bar", grams: 40)],
            source: source
        )
    }

    // MARK: Words

    @Test func countsSayOnePersonAndPeople() {
        #expect(SharedFoodText.confirmationsText(1) == "1 person confirmed")
        #expect(SharedFoodText.confirmationsText(2) == "2 people confirmed")
        #expect(SharedFoodText.confirmationsText(12) == "12 people confirmed")

        #expect(SharedFoodText.communityDetail(confirmations: 1) == "Added by NuMacro users, 1 person confirmed. Check the label")
        #expect(SharedFoodText.communityDetail(confirmations: 4) == "Added by NuMacro users, 4 people confirmed. Check the label")
        #expect(SharedFoodText.communityDetail(confirmations: 0) == "Added by NuMacro users. Not confirmed yet. Check the label")
    }

    @Test func portionSourceLinesForEverySource() {
        let shared = food(source: .community(confirmations: 4))
        #expect(
            SharedFoodText.portionSourceDetail(for: shared)
                == "Added by NuMacro users, 4 people confirmed. Check the label"
        )
        let newShared = food(source: .community(confirmations: 0))
        #expect(
            SharedFoodText.portionSourceDetail(for: newShared)
                == "Added by NuMacro users. Not confirmed yet. Check the label"
        )
        let openFoodFacts = food(source: .community(confirmations: 1))
        #expect(
            SharedFoodText.portionSourceDetail(for: openFoodFacts)
                == FoodText.sourceDetail(.community(confirmations: 1))
        )
        let verified = food(id: "usda:123", source: .verified)
        #expect(SharedFoodText.portionSourceDetail(for: verified) == FoodText.sourceDetail(.verified))
        let yours = food(id: "custom:abc", source: .yours)
        #expect(SharedFoodText.portionSourceDetail(for: yours) == FoodText.sourceDetail(.yours))
    }

    @Test func allWordsStayCalm() {
        let texts: [String] = [
            SharedFoodText.communityEyebrow, SharedFoodText.communityTitle, SharedFoodText.confirmSentence,
            SharedFoodText.logAction, SharedFoodText.matchesLabel, SharedFoodText.fixNumbers,
            SharedFoodText.fixNumbersNotice, SharedFoodText.report, SharedFoodText.reportReasonsTitle,
            SharedFoodText.reportWrongNumbers, SharedFoodText.reportWrongFood, SharedFoodText.reportOther,
            SharedFoodText.reportThanks, SharedFoodText.confirmThanks, SharedFoodText.voteNotSent,
            SharedFoodText.cancel, SharedFoodText.shareSection, SharedFoodText.shareSwitch,
            SharedFoodText.shareSwitchDetail, SharedFoodText.shareOffDetail, SharedFoodText.optInTitle,
            SharedFoodText.optInMessage, SharedFoodText.optInTurnOn, SharedFoodText.optInNotNow,
            SharedFoodText.privacyTitle, SharedFoodText.privacySwitch, SharedFoodText.privacyOnNote,
            SharedFoodText.privacyOffNote, SharedFoodText.privacyWhatSentTitle, SharedFoodText.privacyWhatSent,
            SharedFoodText.privacyPublicTitle, SharedFoodText.privacyPublic,
            SharedFoodText.confirmationsText(0), SharedFoodText.confirmationsText(1),
            SharedFoodText.confirmationsText(5),
            SharedFoodText.communityDetail(confirmations: 0), SharedFoodText.communityDetail(confirmations: 1),
            SharedFoodText.communityDetail(confirmations: 5)
        ]
        let banned = ["—", "error", "invalid", "failed", "unsafe", "warning"]
        for text in texts {
            #expect(!text.isEmpty)
            let lower = text.lowercased()
            for term in banned {
                #expect(!lower.contains(term), "\(text) must not contain \(term)")
            }
        }
    }

    // MARK: Opt-in question

    @Test func optInQuestionAppearsOnce() throws {
        let suiteName = "tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let prompt = SharedFoodPrompt(defaults: defaults)
        let barcoded = food()
        let custom = food(id: "custom:abc")

        // First barcode food with shared foods off: ask.
        #expect(prompt.needsQuestion(for: barcoded, optIn: false))
        #expect(!prompt.hasAsked)
        // Never for a food without a barcode, and never when shared foods are already on.
        #expect(!prompt.needsQuestion(for: custom, optIn: false))
        #expect(!prompt.needsQuestion(for: barcoded, optIn: true))

        prompt.markAsked()
        #expect(prompt.hasAsked)
        #expect(!prompt.needsQuestion(for: barcoded, optIn: false))
        #expect(!prompt.needsQuestion(for: food(id: "barcode:0012000161155", name: "Granola bar"), optIn: false))

        // The answer is remembered on the phone for the next app launch.
        let relaunched = SharedFoodPrompt(defaults: defaults)
        #expect(relaunched.hasAsked)
        #expect(!relaunched.needsQuestion(for: barcoded, optIn: false))
    }

    @Test func shareSwitchRules() {
        let barcoded = food()
        let custom = food(id: "custom:abc")
        #expect(SharedFoodPrompt.shareSwitchDefault(optIn: true))
        #expect(!SharedFoodPrompt.shareSwitchDefault(optIn: false))
        #expect(SharedFoodPrompt.hasValidBarcode(barcoded))
        #expect(!SharedFoodPrompt.hasValidBarcode(custom))
        #expect(SharedFoodPrompt.hasValidBarcode(id: "barcode:0012000161155"))
        #expect(!SharedFoodPrompt.hasValidBarcode(id: "barcode:123"))
        #expect(!SharedFoodPrompt.hasValidBarcode(id: "custom:0012000161155"))
        #expect(!SharedFoodPrompt.hasValidBarcode(id: nil))
    }
}
