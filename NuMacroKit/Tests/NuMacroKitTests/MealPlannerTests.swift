// NuMacroKit/Tests/NuMacroKitTests/MealPlannerTests.swift — weeks add up to the targets, respect every limit, and swaps keep the macros.
import Foundation
import Testing
@testable import NuMacroKit

struct MealPlannerTests {
    private static let bundled = Result {
        MealPlanner(catalog: try RecipeCatalog.load(), foods: try FoodCatalog.load())
    }

    private func planner() throws -> MealPlanner { try Self.bundled.get() }

    private func profile(
        diet: Set<DietTag> = [], allergens: Set<Allergen> = [], likes: [String] = []
    ) -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180, startWeightKg: 80,
            dietTags: diet, allergens: allergens, likedFoods: likes, startDate: Date(timeIntervalSince1970: 1_767_268_800)
        )
    }

    private func targets(_ calories: Int, protein: Int, weightKg: Double = 80) -> Targets {
        Targets.make(
            tdee: calories, dailyChangeKcal: 0, calories: calories, weightKg: weightKg,
            proteinPerKg: Double(protein) / weightKg
        )
    }

    private func total(_ day: [PlannedMeal]) -> Nutrients { day.reduce(.zero) { $0 + $1.nutrients } }

    @Test(arguments: [(1_400, 105), (1_800, 130), (2_200, 150), (2_800, 170), (3_400, 180)])
    func everyDayAddsUpToTheTargets(calories: Int, protein: Int) throws {
        for week in 0..<4 {
            let days = try planner().week(week, profile: profile(), targets: targets(calories, protein: protein))
            #expect(days.count == 7)
            for day in days {
                #expect(day.map(\.meal) == Meal.allCases)
                #expect(Set(day.map(\.recipeID)).count == 4)
                #expect(abs(total(day).kcal - Double(calories)) <= Double(calories) * 0.05, "\(day.map(\.recipeID)) \(total(day).kcal)")
                #expect(total(day).protein >= Double(protein) * 0.9, "\(day.map(\.recipeID)) \(total(day).protein)")
            }
        }
    }

    @Test func everyDayAddsUpForSpecialDiets() throws {
        let planner = try planner()
        let plans: [[DietTag]] = [[.vegan], [.vegetarian], [.pescatarian], [.dairyFree], [.glutenFree]]
        let goal = targets(2_000, protein: 130)
        for diet in plans {
            let person = profile(diet: Set(diet))
            for week in 0..<4 {
                let days = try planner.week(week, profile: person, targets: goal)
                #expect(days.count == 7)
                for day in days {
                    #expect(day.map(\.meal) == Meal.allCases)
                    #expect(Set(day.map(\.recipeID)).count == 4)
                    let label = "\(diet.map(\.rawValue)) week \(week) \(day.map(\.recipeID))"
                    #expect(abs(total(day).kcal - 2_000) <= 2_000 * 0.05, "\(label) \(total(day).kcal) kcal")
                    #expect(total(day).protein >= 130 * 0.9, "\(label) \(total(day).protein) g protein")
                }
            }
        }
    }

    @Test func theSameInputGivesTheSameWeekAndTheNextWeekDiffers() throws {
        let plan = targets(2_200, protein: 150)
        let first = try planner().week(0, profile: profile(), targets: plan)
        #expect(try planner().week(0, profile: profile(), targets: plan) == first)
        #expect(try planner().week(1, profile: profile(), targets: plan) != first)
        for meal in Meal.allCases {
            let used = Set(first.flatMap { $0 }.filter { $0.meal == meal }.map(\.recipeID))
            #expect(used.count <= MealPlanner.recipesPerWeek[meal] ?? 0)
        }
    }

    @Test func dietAndAllergiesAreNeverBroken() throws {
        let planner = try planner()
        let people = DietTag.allCases.map { profile(diet: [$0]) } + Allergen.allCases.map { profile(allergens: [$0]) }
            + [profile(diet: [.vegan, .glutenFree], allergens: [.peanut])]
        for person in people {
            for day in planner.week(0, profile: person, targets: targets(2_000, protein: 130)) {
                for planned in day {
                    let options = [planned] + planner.swaps(for: planned, on: day, profile: person)
                    for option in options {
                        let recipe = try #require(planner.recipe(option.recipeID))
                        #expect(planner.isAllowed(recipe, for: person))
                    }
                }
            }
        }
        let vegan = planner.week(0, profile: profile(diet: [.vegan]), targets: targets(2_000, protein: 130))
        let kinds = Set(vegan.flatMap { $0 }.flatMap(\.items).compactMap { planner.ingredient($0.ingredient)?.kind })
        #expect(kinds == [.plant])
    }

    @Test func likedFoodsComeFirst() throws {
        let planner = try planner()
        let salmon = try #require(planner.recipe("salmon-potatoes-broccoli"))
        #expect(planner.likes(salmon, profile(likes: ["Salmon", "potato", "Cake", " "])) == 2)
        let week = planner.week(0, profile: profile(likes: ["salmon"]), targets: targets(2_200, protein: 150))
        #expect(week.contains { $0.contains { $0.recipeID == salmon.id } })
    }

    @Test func swapsKeepCaloriesAndAreNew() throws {
        let planner = try planner()
        let day = try #require(planner.week(0, profile: profile(), targets: targets(2_200, protein: 150)).first)
        let dinner = try #require(day.first { $0.meal == .dinner })
        let swaps = planner.swaps(for: dinner, on: day, profile: profile())
        #expect(!swaps.isEmpty && swaps.count <= MealPlanner.swapCount)
        #expect(Set(swaps.map(\.recipeID)).isDisjoint(with: day.map(\.recipeID)))
        let best = try #require(swaps.first)
        #expect(best.meal == .dinner && best.target == dinner.nutrients && best.isGoodFit)
    }

    @Test func newTargetsKeepTheRecipes() throws {
        let planner = try planner()
        let day = try #require(planner.week(0, profile: profile(), targets: targets(2_200, protein: 150)).first)
        let more = planner.updated(day, profile: profile(), targets: targets(2_600, protein: 150))
        #expect(more.map(\.recipeID) == day.map(\.recipeID))
        #expect(abs(total(more).kcal - 2_600) <= 130)

        // A new allergy replaces only what no longer fits.
        let noDairy = profile(allergens: [.dairy])
        let safe = planner.updated(day, profile: noDairy, targets: targets(2_200, protein: 150))
        for planned in safe { #expect(planner.isAllowed(try #require(planner.recipe(planned.recipeID)), for: noDairy)) }
    }

    @Test func aPlannedMealLogsAsOneServing() throws {
        let planner = try planner()
        let day = try #require(planner.week(0, profile: profile(), targets: targets(2_200, protein: 150)).first)
        let lunch = try #require(day.first { $0.meal == .lunch })
        let food = try #require(planner.food(for: lunch))
        #expect(food.id.hasPrefix("recipe:\(lunch.recipeID):"))
        #expect(abs(food.nutrients(for: food.defaultAmount).kcal - lunch.nutrients.kcal) < 0.001)
        #expect(food.allergens != nil)
    }

    @Test func nothingAllowedGivesNoMeals() throws {
        let empty = MealPlanner(catalog: RecipeCatalog(ingredients: [], recipes: []), foods: [])
        #expect(empty.week(0, profile: profile(), targets: targets(2_000, protein: 120)) == Array(repeating: [], count: 7))
    }
}
