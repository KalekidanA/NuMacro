// NuMacroKit/Tests/NuMacroKitTests/NutrientsTests.swift — nutrient math, amounts, saved foods and meal suggestions.
import Foundation
import Testing
@testable import NuMacroKit

struct NutrientsTests {
    private let egg = Food(
        id: "usda:1", name: "Egg", per100g: Nutrients(kcal: 143, protein: 12.4, carbs: 1, fat: 9.5),
        portions: [FoodPortion(label: "egg", grams: 50)]
    )

    @Test func twoEggsAre143Calories() {
        let amount = FoodAmount(quantity: 2, portion: egg.portions[0])
        #expect(amount.grams == 100)
        #expect(egg.nutrients(for: amount).kcal == 143)
        #expect(egg.nutrients(for: egg.defaultAmount).kcal == 71.5)
    }

    @Test func unknownStaysUnknownOnOneFoodAndIsZeroInASum() {
        let salted = Nutrients(kcal: 10, protein: 1, carbs: 1, fat: 0, sodiumMg: 200)
        #expect(egg.nutrients(for: egg.defaultAmount).sodiumMg == nil)
        #expect((egg.per100g + salted).sodiumMg == 200)
        #expect((egg.per100g + salted).kcal == 153)
        #expect([salted, egg.per100g].reduce(.zero, +).fiber == 0)
    }

    @Test func amountChoicesAddPlainUnitsOnce() {
        #expect(egg.amountChoices.map(\.label) == ["egg", "g", "oz"])
        var nuts = egg
        nuts.portions = [FoodPortion(label: "oz", grams: 28.35)]
        #expect(nuts.amountChoices.map(\.label) == ["oz", "g"])
        var drink = egg
        drink.isLiquid = true
        #expect(drink.amountChoices.map(\.label) == ["egg", "ml", "fl oz"])
    }

    @Test func foodAndEntrySurviveEncoding() throws {
        var food = egg
        food.brand = "Farm"
        food.allergens = [.egg]
        let entry = FoodEntry(
            id: UUID(), loggedAt: Date(timeIntervalSince1970: 1_000), meal: .lunch, name: food.name, food: food,
            amount: food.defaultAmount, nutrients: food.nutrients(for: food.defaultAmount),
            target: DayTarget(calories: 2_000, proteinGrams: 150)
        )
        let data = try JSONEncoder().encode(entry)
        #expect(try JSONDecoder().decode(FoodEntry.self, from: data) == entry)
    }

    @Test func mealsFollowTheClock() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        func meal(_ hour: Int, _ minute: Int = 0) throws -> Meal {
            let parts = DateComponents(year: 2026, month: 12, day: 16, hour: hour, minute: minute)
            return Meal.suggested(at: try #require(calendar.date(from: parts)), calendar: calendar)
        }
        #expect(try meal(3, 59) == .snack)
        #expect(try meal(4) == .breakfast)
        #expect(try meal(10, 59) == .breakfast)
        #expect(try meal(11) == .lunch)
        #expect(try meal(16) == .snack)
        #expect(try meal(17) == .dinner)
        #expect(try meal(21, 59) == .dinner)
        #expect(try meal(22) == .snack)
    }
}
