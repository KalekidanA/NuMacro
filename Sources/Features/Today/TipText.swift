// Sources/Features/Today/TipText.swift — the words for each tip, in the coaching voice.
import Foundation
import NuMacroKit

enum TipText {
    /// One or two plain sentences for a tip, with its numbers from the Kit.
    static func text(for tip: Tip) -> String {
        switch tip {
        case let .sodium(averageMg, overMg):
            let average = whole(averageMg)
            let over = max(1, Int(overMg.rounded())).formatted()
            return String(
                localized: "Your sodium averages \(average) mg a day, \(over) mg over your limit. Sauces, bread and deli meat add the most."
            )
        case let .protein(gapGrams, ingredient):
            let gap = whole(gapGrams)
            return String(
                localized: "You're averaging \(gap) g of protein under your target. Adding \(foodName(ingredient)) to a meal closes the gap."
            )
        case let .weekend(extraKcal):
            let extra = whole(extraKcal)
            return String(
                localized: "Weekend days average \(extra) kcal more than weekdays. Planning one weekend meal ahead keeps the weekend close to plan."
            )
        case let .fiber(_, per1000Kcal):
            // Round down to one decimal so a number under 12 never reads as 12.
            let per1000 = ((per1000Kcal * 10).rounded(.down) / 10)
                .formatted(.number.precision(.fractionLength(0...1)))
            return String(
                localized: "Your fiber averages \(per1000) g per 1,000 kcal. Beans, oats, fruit or vegetables add fiber."
            )
        case let .weighIns(count):
            switch count {
            case 0:
                return String(localized: "No weigh-ins in the last 7 days. 4 a week lets the plan adapt.")
            case 1:
                return String(localized: "You weighed in once in the last 7 days. 4 a week lets the plan adapt.")
            default:
                return String(localized: "You weighed in \(count) times in the last 7 days. 4 a week lets the plan adapt.")
            }
        case let .logging(days):
            if days == 1 {
                return String(localized: "You logged 1 day in the last 7. 5 logged days let calories follow real intake.")
            }
            return String(localized: "You logged \(days) days in the last 7. 5 logged days let calories follow real intake.")
        }
    }

    /// A food people would recognize for the protein tip.
    static func foodName(_ ingredient: String) -> String {
        switch ingredient {
        case "greek-yogurt":
            String(localized: "Greek yogurt")
        case "chicken-breast":
            String(localized: "chicken breast")
        case "egg":
            String(localized: "eggs")
        case "tuna":
            String(localized: "canned tuna")
        case "tofu":
            String(localized: "tofu")
        case "lentils":
            String(localized: "lentils")
        default:
            String(localized: "a protein-rich food")
        }
    }

    private static func whole(_ value: Double) -> String {
        Int(value.rounded()).formatted()
    }
}
