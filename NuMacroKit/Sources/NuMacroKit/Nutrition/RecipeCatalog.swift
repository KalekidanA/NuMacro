// NuMacroKit/Sources/NuMacroKit/Nutrition/RecipeCatalog.swift — loads the bundled recipes and checks them against the catalog rules.
import Foundation

public struct RecipeCatalog: Codable, Sendable, Equatable {
    public enum LoadError: Error, Equatable {
        case missingFile
    }

    public var ingredients: [Ingredient]
    public var recipes: [Recipe]

    public init(ingredients: [Ingredient], recipes: [Recipe]) {
        self.ingredients = ingredients
        self.recipes = recipes
    }

    /// Every bundled ingredient and recipe, sorted by id.
    public static func load() throws -> RecipeCatalog {
        guard let url = Bundle.module.url(forResource: "recipes", withExtension: "json") else {
            throw LoadError.missingFile
        }
        var catalog = try JSONDecoder().decode(RecipeCatalog.self, from: Data(contentsOf: url))
        catalog.ingredients.sort { $0.id < $1.id }
        catalog.recipes.sort { $0.id < $1.id }
        return catalog
    }

    // MARK: Rules

    /// One line per broken rule. Empty means the catalog is valid. Rules are in plan 2.10.
    public func problems(foods: [Food]) -> [String] {
        let foodsByID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let known = Dictionary(ingredients.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let used = Set(recipes.flatMap { $0.items.map(\.ingredient) })
        var lines = Self.repeated(ingredients.map(\.id)) + Self.repeated(recipes.map(\.id))
        lines += Self.repeated(recipes.map(\.name))
        for ingredient in ingredients {
            var found = Self.problems(of: ingredient)
            if foodsByID[ingredient.foodID] == nil { found.append("\(ingredient.foodID) isn't a bundled food") }
            if !used.contains(ingredient.id) { found.append("no recipe uses it") }
            lines += found.map { "\(ingredient.id): \($0)" }
        }
        for recipe in recipes {
            lines += Self.problems(of: recipe, ingredients: known, foods: foodsByID).map { "\(recipe.id): \($0)" }
        }
        return lines
    }

    /// Fewest recipes per meal that anyone may be left with, whatever one diet or allergy they have.
    public static let minimumPerMeal: [Meal: Int] = [.breakfast: 4, .lunch: 6, .dinner: 6, .snack: 4]

    /// One line for every diet or allergy that leaves too few recipes for a meal.
    public func coverageProblems() -> [String] {
        let known = Dictionary(ingredients.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var lines: [String] = []
        func check(_ limit: String, _ isAllowed: ([Ingredient]) -> Bool) {
            let allowed = recipes.filter { isAllowed($0.items.compactMap { known[$0.ingredient] }) }
            for meal in Meal.allCases {
                let count = allowed.filter { $0.meals.contains(meal) }.count
                let needed = Self.minimumPerMeal[meal] ?? 0
                if count < needed { lines.append("\(limit): \(count) of \(needed) for \(meal.rawValue)") }
            }
        }
        for tag in DietTag.allCases { check(tag.rawValue) { tag.allows($0) } }
        for allergen in Allergen.allCases {
            check("no \(allergen.rawValue)") { !$0.contains { $0.allergens.contains(allergen) } }
        }
        return lines
    }

    private static func repeated(_ ids: [String]) -> [String] {
        var seen: Set<String> = []
        return ids.filter { !seen.insert($0).inserted }.map { "\($0): used more than once" }
    }

    private static func problems(of ingredient: Ingredient) -> [String] {
        var lines: [String] = []
        func check(_ isValid: Bool, _ problem: String) {
            if !isValid { lines.append(problem) }
        }
        check(isKebab(ingredient.id), "id is not kebab-case")
        check(isCleanText(ingredient.name), "name is empty or has an em-dash")
        check(ingredient.stepGrams > 0, "stepGrams is not over 0")
        check((ingredient.unit?.grams ?? 1) > 0 && (ingredient.pack?.grams ?? 1) > 0, "a unit or pack is not over 0 g")
        let needed: [IngredientKind: Allergen] = [.dairy: .dairy, .egg: .egg, .fish: .fish, .shellfish: .shellfish]
        if let allergen = needed[ingredient.kind] {
            check(ingredient.allergens.contains(allergen), "\(ingredient.kind.rawValue) needs the \(allergen.rawValue) allergen")
        }
        return lines
    }

    private static func problems(
        of recipe: Recipe, ingredients: [String: Ingredient], foods: [String: Food]
    ) -> [String] {
        var lines: [String] = []
        func check(_ isValid: Bool, _ problem: String) {
            if !isValid { lines.append(problem) }
        }
        check(isKebab(recipe.id), "id is not kebab-case")
        check(isCleanText(recipe.name), "name is empty or has an em-dash")
        check(!recipe.meals.isEmpty, "meals are empty")
        check((2...5).contains(recipe.items.count), "needs 2 to 5 ingredients")
        check(Set(recipe.items.map(\.ingredient)).count == recipe.items.count, "an ingredient is listed twice")
        check(recipe.items.contains { !$0.isFixed }, "every ingredient is fixed")
        check((1...4).contains(recipe.steps.count) && recipe.steps.allSatisfy(isCleanText), "needs 1 to 4 steps without em-dashes")
        check((1...60).contains(recipe.minutes), "minutes are not from 1 to 60")
        check((0...4).contains(recipe.keepsDays), "keepsDays is not from 0 to 4")
        var kcal = 0.0
        for item in recipe.items {
            guard let ingredient = ingredients[item.ingredient] else {
                lines.append("\(item.ingredient) isn't an ingredient")
                continue
            }
            let steps = item.grams / ingredient.stepGrams
            check(steps >= 1 && steps == steps.rounded(), "\(item.ingredient) isn't a whole number of steps")
            kcal += (foods[ingredient.foodID]?.per100g.kcal ?? 0) * item.grams / 100
        }
        for meal in recipe.meals {
            let range = meal == .snack ? 200.0...450.0 : 400.0...800.0
            check(range.contains(kcal), "\(Int(kcal)) kcal doesn't fit a \(meal.rawValue)")
        }
        return lines
    }

    private static func isKebab(_ id: String) -> Bool {
        id.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil
    }

    private static func isCleanText(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !text.contains("\u{2014}")
    }
}
