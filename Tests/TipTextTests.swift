// Tests/TipTextTests.swift — the words for each tip: numbers, foods and the coaching voice rules.
import Foundation
import NuMacroKit
import Testing
@testable import NuMacro

struct TipTextTests {
    @Test func sodiumSaysHowFarOverAndWhatAddsIt() {
        let text = TipText.text(for: .sodium(averageMg: 2450, overMg: 450))
        #expect(text == "Your sodium averages \(2450.formatted()) mg a day, 450 mg over your limit. Sauces, bread and deli meat add the most.")
    }

    @Test func proteinSaysTheGapAndOneFood() {
        let text = TipText.text(for: .protein(gapGrams: 20, ingredient: "tofu"))
        #expect(text == "You're averaging 20 g of protein under your target. Adding tofu to a meal closes the gap.")

        let names = [
            "greek-yogurt": "Greek yogurt", "chicken-breast": "chicken breast", "egg": "eggs",
            "tuna": "canned tuna", "tofu": "tofu", "lentils": "lentils"
        ]
        for (id, name) in names {
            #expect(TipText.foodName(id) == name)
            #expect(TipText.text(for: .protein(gapGrams: 15, ingredient: id)).contains(name))
        }
        #expect(TipText.foodName("something-else") == "a protein-rich food")
    }

    @Test func aVeganNeverReadsAboutYogurt() throws {
        let catalog = try RecipeCatalog.load()
        let allowed = try #require(Tips.allowedProteinIngredient(
            dietTags: [.vegan], allergens: [], ingredients: catalog.ingredients
        ))
        let text = TipText.text(for: .protein(gapGrams: 20, ingredient: allowed))
        #expect(!text.lowercased().contains("yogurt"))
        #expect(text.contains("tofu"))
    }

    @Test func weekendFiberWeighInsAndLoggingSayTheirNumbers() {
        #expect(TipText.text(for: .weekend(extraKcal: 480)).contains("480 kcal"))
        #expect(TipText.text(for: .weekend(extraKcal: 480)).contains("Planning one weekend meal ahead"))

        let fiber = TipText.text(for: .fiber(perDayGrams: 18, per1000Kcal: 11.95))
        #expect(fiber.contains("11.9 g per 1,000 kcal"))
        #expect(fiber.contains("Beans, oats, fruit or vegetables"))

        #expect(TipText.text(for: .weighIns(count: 0)).hasPrefix("No weigh-ins"))
        #expect(TipText.text(for: .weighIns(count: 1)).contains("once in the last 7 days"))
        #expect(TipText.text(for: .weighIns(count: 3)).contains("3 times in the last 7 days"))
        #expect(TipText.text(for: .weighIns(count: 3)).contains("4 a week lets the plan adapt"))

        #expect(TipText.text(for: .logging(days: 1)).contains("You logged 1 day in the last 7."))
        #expect(TipText.text(for: .logging(days: 3)).contains("You logged 3 days in the last 7."))
        #expect(TipText.text(for: .logging(days: 3)).contains("5 logged days let calories follow real intake"))
    }

    @Test func everyTipFollowsTheVoiceRules() {
        var texts: [String] = [
            TipText.text(for: .sodium(averageMg: 2400, overMg: 400)),
            TipText.text(for: .weekend(extraKcal: 450)),
            TipText.text(for: .fiber(perDayGrams: 15, per1000Kcal: 8.4)),
            TipText.text(for: .weighIns(count: 0)),
            TipText.text(for: .weighIns(count: 1)),
            TipText.text(for: .weighIns(count: 2)),
            TipText.text(for: .logging(days: 1)),
            TipText.text(for: .logging(days: 4))
        ]
        for ingredient in Tips.proteinIngredients {
            texts.append(TipText.text(for: .protein(gapGrams: 18, ingredient: ingredient)))
        }
        for text in texts {
            #expect(!text.isEmpty)
            let lower = text.lowercased()
            #expect(!text.contains("—"))
            #expect(!lower.contains("missed"))
            #expect(!lower.contains("bad"))
            #expect(!lower.contains("should"))
        }
    }
}
