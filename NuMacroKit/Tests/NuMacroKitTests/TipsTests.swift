// NuMacroKit/Tests/NuMacroKitTests/TipsTests.swift — each tip rule, their order, and the 7-day cooldown.
import Foundation
import Testing
@testable import NuMacroKit

struct TipsTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
    /// Wednesday 2026-01-14 12:00 UTC.
    private let today = Date(timeIntervalSince1970: 1_768_392_000)

    private let targets = Targets(
        tdee: 2400, dailyChangeKcal: 0, calories: 2000, proteinGrams: 150, fatGrams: 60, carbGrams: 240
    )

    private func day(_ offset: Int) -> Date {
        today.addingTimeInterval(Double(offset) * 86_400)
    }

    private func intake(_ offset: Int, kcal: Double = 2000, protein: Double = 150) -> DayIntake {
        DayIntake(
            day: day(offset), kcal: kcal, proteinGrams: protein,
            target: DayTarget(calories: 2000, proteinGrams: 150)
        )
    }

    /// Five logged days with protein on target, equal calories on weekdays and weekends, 4 weigh-ins:
    /// nothing fires unless the test makes it.
    private func quietFacts(logged: [DayIntake]? = nil) -> TipFacts {
        TipFacts(
            logged: logged ?? [-5, -4, -3, -2, -1].map { intake($0) },
            weighInsLast7: 4,
            targets: targets,
            today: today,
            calendar: calendar
        )
    }

    // MARK: Sodium

    @Test func sodiumNeedsALimitAndAnAverageAboveIt() {
        var facts = quietFacts(logged: [])
        facts.sodiumPerDay = 2500
        #expect(Tips.today(facts) == nil)

        facts.sodiumLimitMg = 2000
        facts.sodiumPerDay = 2000
        #expect(Tips.today(facts) == nil)
        facts.sodiumPerDay = 2001
        #expect(Tips.today(facts) == .sodium(averageMg: 2001, overMg: 1))
        facts.sodiumPerDay = 2450
        #expect(Tips.today(facts) == .sodium(averageMg: 2450, overMg: 450))
    }

    // MARK: Protein

    @Test func proteinNeedsFiveLoggedDaysAndFifteenGramsUnder() {
        var facts = quietFacts(logged: [-4, -3, -2, -1].map { intake($0, protein: 100) })
        facts.allowedProteinIngredient = "tofu"
        #expect(Tips.today(facts) == .logging(days: 4)) // Only 4 days, so protein doesn't fire.

        facts = quietFacts(logged: [-5, -4, -3, -2, -1].map { intake($0, protein: 135.1) })
        facts.allowedProteinIngredient = "tofu"
        #expect(Tips.today(facts) == nil) // 14.9 g under.

        facts = quietFacts(logged: [-5, -4, -3, -2, -1].map { intake($0, protein: 135) })
        facts.allowedProteinIngredient = "tofu"
        #expect(Tips.today(facts) == .protein(gapGrams: 15, ingredient: "tofu"))

        facts = quietFacts(logged: [-5, -4, -3, -2, -1].map { intake($0, protein: 100) })
        facts.allowedProteinIngredient = nil
        #expect(Tips.today(facts) == nil) // No food to suggest.
    }

    // MARK: Weekend

    @Test func weekendComparesLoggedWeekendDaysWithThreeOrMoreWeekdays() {
        // Tuesday, Monday, Friday, Saturday, Sunday (offsets -1, -2, -5, -4, -3).
        func facts(weekendKcal: Double) -> TipFacts {
            quietFacts(logged: [
                intake(-5, kcal: 1800), intake(-2, kcal: 1800), intake(-1, kcal: 1800),
                intake(-4, kcal: weekendKcal), intake(-3, kcal: weekendKcal)
            ])
        }
        #expect(Tips.today(facts(weekendKcal: 2199)) == nil) // 399 kcal more.
        let tip = Tips.today(facts(weekendKcal: 2200))
        #expect(tip == .weekend(extraKcal: 400))
    }

    @Test func weekendNeedsAtLeastThreeWeekdays() {
        // Two weekdays (Mon -16, Tue -15) and three weekend days (Sat -18, Sun -17, Sat -11).
        let twoWeekdays = quietFacts(logged: [
            intake(-16, kcal: 1800), intake(-15, kcal: 1800),
            intake(-18, kcal: 2200), intake(-17, kcal: 2200), intake(-11, kcal: 2200)
        ])
        #expect(Tips.today(twoWeekdays) == nil)

        // Three weekdays and no weekend day.
        let noWeekend = quietFacts(logged: [-5, -4, -3, -2, -1].map { intake($0, kcal: 1800) })
        #expect(Tips.today(noWeekend) == nil)
    }

    // MARK: Fiber

    @Test func fiberNeedsFiveLoggedDaysAndUnderTwelvePerThousandKcal() {
        var facts = quietFacts(logged: [-4, -3, -2, -1].map { intake($0, kcal: 2000) })
        facts.fiberPerDay = 1
        #expect(Tips.today(facts) == .logging(days: 4)) // Only 4 days, so fiber doesn't fire.

        facts = quietFacts()
        facts.fiberPerDay = nil
        #expect(Tips.today(facts) == nil) // Unknown fiber.

        facts.fiberPerDay = 24 // 24 g over 2,000 kcal = 12 g per 1,000 kcal.
        #expect(Tips.today(facts) == nil)

        facts.fiberPerDay = 23.9
        let tip = Tips.today(facts)
        #expect(tip == .fiber(perDayGrams: 23.9, per1000Kcal: 11.95))
    }

    // MARK: Weigh-ins

    @Test func weighInsUnderFourAreSuggested() {
        var facts = quietFacts(logged: [])
        facts.weighInsLast7 = 4
        #expect(Tips.today(facts) == nil)
        facts.weighInsLast7 = 3
        #expect(Tips.today(facts) == .weighIns(count: 3))
        facts.weighInsLast7 = 0
        #expect(Tips.today(facts) == .weighIns(count: 0))
    }

    // MARK: Logging

    @Test func loggingTipsForOneToFourLoggedDays() {
        var facts = quietFacts(logged: [])
        facts.weighInsLast7 = 4
        #expect(Tips.today(facts) == nil)

        facts.logged = [intake(-1)]
        #expect(Tips.today(facts) == .logging(days: 1))
        facts.logged = [-4, -3, -2, -1].map { intake($0) }
        #expect(Tips.today(facts) == .logging(days: 4))
        facts.logged = [-5, -4, -3, -2, -1].map { intake($0) }
        #expect(Tips.today(facts) == nil)
    }

    // MARK: Order

    @Test func theFirstRuleThatFitsWins() {
        // Every rule fits at once.
        var facts = TipFacts(
            logged: [-5, -4, -3, -2, -1].map { intake($0, kcal: 2200, protein: 100) },
            weighInsLast7: 1,
            targets: targets,
            fiberPerDay: 10,
            sodiumPerDay: 2600,
            sodiumLimitMg: 2000,
            allowedProteinIngredient: "tofu",
            today: today,
            calendar: calendar
        )
        facts.logged[4].kcal = 1000 // A light weekday, so the weekend days average higher.
        #expect(Tips.today(facts)?.kind == .sodium)

        // Sodium cooling down: protein is next.
        facts.recentTips = [.sodium: day(-1)]
        #expect(Tips.today(facts) == .protein(gapGrams: 50, ingredient: "tofu"))

        // Protein cooling down too: weekend is next.
        facts.recentTips = [.sodium: day(-1), .protein: day(-1)]
        #expect(Tips.today(facts)?.kind == .weekend)

        // And down to logging when everything above is cooling.
        facts.recentTips = [
            .sodium: day(-1), .protein: day(-1), .weekend: day(-1), .fiber: day(-1), .weighIns: day(-1)
        ]
        #expect(Tips.today(facts) == nil) // 5 logged days, so logging doesn't fit either.

        facts.logged.removeLast()
        #expect(Tips.today(facts) == .logging(days: 4))
    }

    // MARK: Cooldown

    @Test func aTipStaysAllDayThenRestsForSevenDays() {
        var facts = quietFacts(logged: [-5, -4, -3, -2, -1].map { intake($0, protein: 120) })
        facts.allowedProteinIngredient = "lentils"
        let expected = Tip.protein(gapGrams: 30, ingredient: "lentils")

        #expect(Tips.today(facts) == expected)

        facts.recentTips = [.protein: today]
        #expect(Tips.today(facts) == expected) // Same day.

        facts.recentTips = [.protein: day(-1)]
        #expect(Tips.today(facts) == nil) // 1 day later.

        facts.recentTips = [.protein: day(-6)]
        #expect(Tips.today(facts) == nil) // 6 days later.

        facts.recentTips = [.protein: day(-7)]
        #expect(Tips.today(facts) == expected) // 7 days later.
    }

    @Test func aCoolingTipLetsTheNextRuleShow() {
        var facts = quietFacts(logged: [-5, -4, -3, -2, -1].map { intake($0, protein: 120) })
        facts.allowedProteinIngredient = "lentils"
        facts.weighInsLast7 = 2
        facts.recentTips = [.protein: day(-2)]
        #expect(Tips.today(facts) == .weighIns(count: 2))
    }

    // MARK: Protein foods

    @Test func aVeganIsNeverOfferedYogurt() throws {
        let catalog = try RecipeCatalog.load()
        let vegan = Tips.allowedProteinIngredient(
            dietTags: [.vegan], allergens: [], ingredients: catalog.ingredients
        )
        #expect(vegan == "tofu")
        #expect(vegan != "greek-yogurt")

        let veganWithSoyAllergy = Tips.allowedProteinIngredient(
            dietTags: [.vegan], allergens: [.soy], ingredients: catalog.ingredients
        )
        #expect(veganWithSoyAllergy == "lentils")

        let dairyAllergy = Tips.allowedProteinIngredient(
            dietTags: [], allergens: [.dairy], ingredients: catalog.ingredients
        )
        #expect(dairyAllergy == "chicken-breast")

        let noAllergy = Tips.allowedProteinIngredient(
            dietTags: [], allergens: [], ingredients: catalog.ingredients
        )
        #expect(noAllergy == "greek-yogurt")
    }
}
