// NuMacroKit/Tests/NuMacroKitTests/MealWeekTests.swift — when a saved week changes, and what stays.
import Foundation
import Testing
@testable import NuMacroKit

struct MealWeekTests {
    private static let bundled = Result {
        MealPlanner(catalog: try RecipeCatalog.load(), foods: try FoodCatalog.load())
    }

    private func planner() throws -> MealPlanner { try Self.bundled.get() }

    private func profile(diet: Set<DietTag> = [], allergens: Set<Allergen> = []) -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180, startWeightKg: 80,
            dietTags: diet, allergens: allergens, startDate: Date(timeIntervalSince1970: 1_767_268_800)
        )
    }

    private func targets(_ calories: Int) -> Targets {
        Targets.make(tdee: calories, dailyChangeKcal: 0, calories: calories, weightKg: 80, proteinPerKg: 1.8)
    }

    private func kcal(_ day: [PlannedMeal]) -> Double { day.reduce(0) { $0 + $1.nutrients.kcal } }

    @Test func rotationCountsWeeksFromJanuary4() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        func index(_ month: Int, _ day: Int, year: Int = 2026) throws -> Int {
            let date = try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
            return MealWeek.rotationIndex(firstDay: date, calendar: calendar)
        }
        #expect(try index(12, 28, year: 2025) == 0)
        #expect(try index(1, 4) == 0)
        #expect(try index(1, 5) == 0)
        #expect(try index(1, 11) == 1)
        // After the clocks change.
        #expect(try index(3, 15) == 10)
    }

    @Test func loggedMealsStayAndTheOthersFillTheDay() throws {
        let planner = try planner()
        var week = MealWeek(index: 0, planner: planner, profile: profile(), targets: targets(2_200))
        let before = week
        let changed = week.follow(
            profile: profile(), targets: targets(2_500), from: 2, index: 0, planner: planner
        ) { $0.meal == .breakfast && $1 == 2 }
        #expect(changed)
        #expect(week.days[0..<2] == before.days[0..<2])
        #expect(week.days[2].first == before.days[2].first)
        #expect(week.days[3].first != before.days[3].first)
        for day in week.days[2...] { #expect(abs(kcal(day) - 2_500) <= 125) }
        #expect(week.days.map { $0.map(\.recipeID) } == before.days.map { $0.map(\.recipeID) })
    }

    @Test func aNewDietNeverRepeatsARecipeOnADay() throws {
        let planner = try planner()
        var week = MealWeek(index: 0, planner: planner, profile: profile(), targets: targets(2_000))
        let vegan = profile(diet: [.vegan])
        let changed = week.follow(profile: vegan, targets: targets(2_000), from: 0, index: 0, planner: planner) { _, _ in false }
        #expect(changed)
        for day in week.days {
            #expect(day.map(\.meal) == Meal.allCases)
            #expect(Set(day.map(\.recipeID)).count == 4)
            #expect(day.allSatisfy { planner.isAllowed($0, for: vegan) })
        }
    }

    @Test func missingMealsComeBackWhenALimitIsRemoved() throws {
        let foods = try FoodCatalog.load()
        var catalog = try RecipeCatalog.load()
        let vegan = profile(diet: [.vegan])
        let full = MealPlanner(catalog: catalog, foods: foods)
        catalog.recipes.removeAll { recipe in
            recipe.meals.contains(.breakfast) && full.isAllowed(recipe, for: vegan)
        }
        let planner = MealPlanner(catalog: catalog, foods: foods)
        var week = MealWeek(index: 0, planner: planner, profile: vegan, targets: targets(2_000))
        #expect(week.days.allSatisfy { !$0.contains { $0.meal == .breakfast } })
        let changed = week.follow(profile: profile(), targets: targets(2_000), from: 0, index: 0, planner: planner) { _, _ in false }
        #expect(changed)
        #expect(week.days.allSatisfy { $0.map(\.meal) == Meal.allCases })
    }
}
