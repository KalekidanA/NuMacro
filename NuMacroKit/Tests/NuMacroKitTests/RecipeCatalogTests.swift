// NuMacroKit/Tests/NuMacroKitTests/RecipeCatalogTests.swift — the bundled recipes follow the rules, and broken ones are caught.
import Foundation
import Testing
@testable import NuMacroKit

struct RecipeCatalogTests {
    private static let foods = Result { try FoodCatalog.load() }

    @Test func bundledRecipesFollowTheRules() throws {
        let catalog = try RecipeCatalog.load()
        #expect(catalog.problems(foods: try Self.foods.get()) == [])
        #expect(catalog.coverageProblems() == [])
        for meal in Meal.allCases { #expect(catalog.recipes.contains { $0.meals.contains(meal) }) }
    }

    @Test func recipeCountsCoverEveryMeal() throws {
        let catalog = try RecipeCatalog.load()
        #expect((70...90).contains(catalog.recipes.count))
        let minimums: [(Meal, Int)] = [(.breakfast, 16), (.lunch, 28), (.dinner, 28), (.snack, 16)]
        for (meal, minimum) in minimums {
            let count = catalog.recipes.filter { $0.meals.contains(meal) }.count
            #expect(count >= minimum, "\(meal.rawValue): \(count) recipes")
        }
    }

    @Test func everyRecipeFitsItsMealsByProtein() throws {
        let catalog = try RecipeCatalog.load()
        let foodsByID = Dictionary(uniqueKeysWithValues: try Self.foods.get().map { ($0.id, $0) })
        let ingredients = Dictionary(uniqueKeysWithValues: catalog.ingredients.map { ($0.id, $0) })
        for recipe in catalog.recipes {
            let protein = recipe.items.reduce(0.0) { sum, item in
                guard let ingredient = ingredients[item.ingredient], let food = foodsByID[ingredient.foodID] else {
                    return sum
                }
                return sum + food.per100g.protein * item.grams / 100
            }
            for meal in recipe.meals {
                let needed = meal == .snack ? 7.0 : 25.0
                #expect(protein >= needed, "\(recipe.id) \(meal.rawValue): \(protein) g protein")
            }
        }
    }

    @Test func brokenEntriesAreCaught() throws {
        var catalog = try RecipeCatalog.load()
        catalog.ingredients[0].foodID = "usda:0"
        catalog.recipes[0].items.append(RecipeItem(ingredient: "moon-dust", grams: 10))
        catalog.recipes[1].id = catalog.recipes[2].id
        catalog.recipes[3].steps = []
        let problems = catalog.problems(foods: try Self.foods.get()).joined(separator: "\n")
        #expect(problems.contains("usda:0 isn't a bundled food"))
        #expect(problems.contains("moon-dust isn't an ingredient"))
        #expect(problems.contains("\(catalog.recipes[2].id): used more than once"))
        #expect(problems.contains("needs 1 to 4 steps"))
    }

    @Test func coverageNamesTheGap() {
        let lines = RecipeCatalog(ingredients: [], recipes: []).coverageProblems()
        #expect(lines.contains("vegan: 0 of 4 for breakfast"))
        #expect(lines.contains("no dairy: 0 of 6 for dinner"))
        #expect(lines.count == (DietTag.allCases.count + Allergen.allCases.count) * Meal.allCases.count)
    }

    @Test func dietsFollowTheIngredients() throws {
        let known = Dictionary(uniqueKeysWithValues: try RecipeCatalog.load().ingredients.map { ($0.id, $0) })
        func meal(_ ids: String...) throws -> [Ingredient] { try ids.map { try #require(known[$0]) } }
        let beefAndCheese = try meal("ground-beef", "cottage-cheese")
        #expect(!DietTag.kosher.allows(beefAndCheese))
        #expect(DietTag.kosher.allows(try meal("ground-beef", "potato")))
        #expect(DietTag.halal.allows(beefAndCheese))
        #expect(!DietTag.vegetarian.allows(try meal("tuna", "tomato")))
        #expect(DietTag.pescatarian.allows(try meal("tuna", "tomato")))
        #expect(DietTag.vegetarian.allows(try meal("egg", "milk")))
        #expect(!DietTag.vegan.allows(try meal("egg", "spinach")))
        #expect(!DietTag.glutenFree.allows(try meal("tofu", "soy-sauce")))
        #expect(!DietTag.dairyFree.allows(try meal("whey-protein", "banana")))
    }
}
