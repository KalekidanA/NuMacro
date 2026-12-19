// NuMacroKit/Tests/NuMacroKitTests/PrepPlanTests.swift — batches to cook ahead and the days they cover.
import Foundation
import Testing
@testable import NuMacroKit

struct PrepPlanTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private func day(_ offset: Int) -> Date {
        Date(timeIntervalSince1970: 1_767_225_600 + Double(offset) * 86_400)
    }

    private func planner(keepsDays: Int) -> MealPlanner {
        func ingredient(_ id: String) -> Ingredient {
            Ingredient(id: id, name: id, foodID: "usda:\(id)", aisle: .produce, kind: .plant, stepGrams: 10)
        }
        let ingredients = [ingredient("chicken"), ingredient("rice")]
        let foods = ingredients.map {
            Food(
                id: $0.foodID, name: $0.name, per100g: Nutrients(kcal: 100, protein: 10, carbs: 10, fat: 2),
                portions: [FoodPortion(label: "100 g", grams: 100)]
            )
        }
        let recipe = Recipe(
            id: "chicken-rice", name: "Chicken rice", meals: [.lunch],
            items: [RecipeItem(ingredient: "chicken", grams: 100), RecipeItem(ingredient: "rice", grams: 100)],
            steps: ["Cook it."], minutes: 10, keepsDays: keepsDays
        )
        return MealPlanner(catalog: RecipeCatalog(ingredients: ingredients, recipes: [recipe]), foods: foods)
    }

    private func planned(chicken: Double, rice: Double) -> PlannedMeal {
        PlannedMeal(
            meal: .lunch, recipeID: "chicken-rice",
            items: [PlannedItem(ingredient: "chicken", grams: chicken), PlannedItem(ingredient: "rice", grams: rice)],
            nutrients: .zero, target: .zero
        )
    }

    private func plan(_ days: [(Int, Double, Double)], keepsDays: Int) -> PrepPlan {
        let entries = days.map { offset, chicken, rice in
            PrepPlan.DayPlan(day: day(offset), meals: [planned(chicken: chicken, rice: rice)])
        }
        return PrepPlan(days: entries, planner: planner(keepsDays: keepsDays), calendar: calendar)
    }

    @Test func aRecipeThatComesBackWithinItsDaysIsOneBatch() {
        // Days 1, 3 and 5, keeping 3 days: days 1 and 3 are one batch; day 5 is a single serving, so not listed.
        let result = plan([(1, 100, 150), (3, 120, 80), (5, 200, 200)], keepsDays: 3)
        #expect(result.batches.count == 1)
        let batch = result.batches[0]
        #expect(batch.recipeID == "chicken-rice")
        #expect(batch.name == "Chicken rice")
        #expect(batch.cookDay == day(1))
        #expect(batch.days == [day(1), day(3)])
        #expect(batch.items == [
            PlannedItem(ingredient: "chicken", grams: 220),
            PlannedItem(ingredient: "rice", grams: 230)
        ])
        #expect(batch.steps == ["Cook it."])
        #expect(batch.minutes == 10)
    }

    @Test func aDayPastKeepsDaysStartsANewBatch() {
        // Keeping 2 days: days 1 and 2 are one batch; day 4 is 3 days after day 1, so days 4 and 5 are a second.
        let result = plan([(1, 100, 100), (2, 100, 100), (4, 150, 50), (5, 150, 50)], keepsDays: 2)
        #expect(result.batches.count == 2)
        #expect(result.batches[0].cookDay == day(1))
        #expect(result.batches[0].days == [day(1), day(2)])
        #expect(result.batches[0].items.map(\.grams) == [200, 200])
        #expect(result.batches[1].cookDay == day(4))
        #expect(result.batches[1].days == [day(4), day(5)])
        #expect(result.batches[1].items.map(\.grams) == [300, 100])
    }

    @Test func singleServingsAndFreshRecipesAreNotListed() {
        #expect(plan([(1, 100, 100)], keepsDays: 3).batches.isEmpty)
        #expect(plan([(1, 100, 100), (2, 100, 100)], keepsDays: 0).batches.isEmpty)
        #expect(plan([], keepsDays: 3).batches.isEmpty)
    }

    @Test func batchesAreSortedByCookDay() {
        let entries = [
            PrepPlan.DayPlan(day: day(5), meals: [planned(chicken: 100, rice: 100)]),
            PrepPlan.DayPlan(day: day(1), meals: [planned(chicken: 100, rice: 100)]),
            PrepPlan.DayPlan(day: day(4), meals: [planned(chicken: 100, rice: 100)]),
            PrepPlan.DayPlan(day: day(2), meals: [planned(chicken: 100, rice: 100)])
        ]
        let result = PrepPlan(days: entries, planner: planner(keepsDays: 2), calendar: calendar)
        #expect(result.batches.map(\.cookDay) == [day(1), day(4)])
        #expect(result.batches.map(\.days) == [[day(1), day(2)], [day(4), day(5)]])
    }
}
