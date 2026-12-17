// NuMacroKit/Sources/NuMacroKit/Nutrition/MealPlanner.swift — picks a week of meals that fit the person, and swaps for each of them.
import Foundation

/// Build it once, off the main thread. Rules are in plan 2.10.
public struct MealPlanner: Sendable {
    /// What each meal gets of the day.
    public static let shares: [Meal: Double] = [.breakfast: 0.25, .lunch: 0.3, .dinner: 0.3, .snack: 0.15]
    /// Different recipes in a week. Few, so shopping and cooking stay simple.
    public static let recipesPerWeek: [Meal: Int] = [.breakfast: 2, .lunch: 2, .dinner: 3, .snack: 2]
    public static let swapCount = 5

    private let recipes: [Recipe]
    private let ingredients: [String: Ingredient]
    private let foods: [String: Food]

    /// Recipes with an unknown ingredient or food are left out.
    public init(catalog: RecipeCatalog, foods: [Food]) {
        let needed = Set(catalog.ingredients.map(\.foodID))
        let known = Dictionary(
            foods.filter { needed.contains($0.id) }.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }
        )
        let usable = Dictionary(
            catalog.ingredients.filter { known[$0.foodID] != nil }.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        self.foods = known
        ingredients = usable
        recipes = catalog.recipes
            .filter { $0.items.allSatisfy { usable[$0.ingredient] != nil } }
            .sorted { $0.id < $1.id }
    }

    public func recipe(_ id: String) -> Recipe? { recipes.first { $0.id == id } }
    public func ingredient(_ id: String) -> Ingredient? { ingredients[id] }

    // MARK: Who can eat what

    /// Follows every diet and allergy in the profile. These are hard rules: nothing overrides them.
    public func isAllowed(_ recipe: Recipe, for profile: UserProfile) -> Bool {
        let parts = recipe.items.compactMap { ingredients[$0.ingredient] }
        return parts.count == recipe.items.count
            && profile.dietTags.allSatisfy { $0.allows(parts) }
            && !parts.contains { !profile.allergens.isDisjoint(with: $0.allergens) }
    }

    /// How many of the foods the user likes are in the recipe.
    func likes(_ recipe: Recipe, _ profile: UserProfile) -> Int {
        let names = [recipe.name] + recipe.items.compactMap { ingredients[$0.ingredient]?.name }
        let words = Set(names.flatMap { FoodSearch.words(in: $0) }.map(\.stem))
        return profile.likedFoods.filter { liked in
            let likedWords = FoodSearch.words(in: liked).map(\.stem)
            return !likedWords.isEmpty && likedWords.allSatisfy(words.contains)
        }.count
    }

    // MARK: Portions

    /// The recipe with portions fitted to the target.
    public func fit(_ recipe: Recipe, as meal: Meal, to target: Nutrients) -> PlannedMeal {
        let parts = recipe.items.compactMap { item -> PortionSolver.Part? in
            guard let ingredient = ingredients[item.ingredient], let food = foods[ingredient.foodID] else { return nil }
            return PortionSolver.Part(
                per100g: food.per100g, grams: item.grams, stepGrams: ingredient.stepGrams, isFixed: item.isFixed
            )
        }
        let grams = PortionSolver.solve(parts, target: target)
        let total = zip(parts, grams).reduce(Nutrients.zero) { $0 + $1.0.per100g.scaled(by: $1.1 / 100) }
        return PlannedMeal(
            meal: meal,
            recipeID: recipe.id,
            items: zip(recipe.items, grams).map { PlannedItem(ingredient: $0.ingredient, grams: $1) },
            nutrients: total,
            target: target
        )
    }

    // MARK: A week

    /// Seven days of breakfast, lunch, dinner and snack. Another `weekIndex` gives other recipes.
    /// A meal nothing is allowed for is left out.
    public func week(_ weekIndex: Int, profile: UserProfile, targets: Targets) -> [[PlannedMeal]] {
        let day = Self.nutrients(targets)
        var picks: [Meal: [Recipe]] = [:]
        var taken: Set<String> = []
        for meal in Meal.allCases {
            let count = Self.recipesPerWeek[meal] ?? 1
            let ranked = ranked(for: meal, target: day.scaled(by: Self.shares[meal] ?? 0), profile: profile)
            // Lunch and dinner share recipes, so a week doesn't use one for both unless there is no other.
            let fresh = ranked.filter { !taken.contains($0.recipe.id) }
            let pool = Self.pool(fresh.isEmpty ? ranked : fresh, weeks: 2, perWeek: count)
            guard !pool.isEmpty else { continue }
            let start = max(weekIndex, 0) * count
            let chosen = (0..<min(count, pool.count)).map { pool[(start + $0) % pool.count].recipe }
            picks[meal] = chosen
            taken.formUnion(chosen.map(\.id))
        }
        return (0..<7).map { dayIndex in
            let recipes = Meal.allCases.compactMap { meal in
                picks[meal].map { (meal, $0[dayIndex % $0.count]) }
            }
            return portions(recipes, of: day)
        }
    }

    /// The same recipes with portions for new targets. Recipes that no longer fit the diet or allergies are
    /// replaced by their best swap.
    public func updated(_ day: [PlannedMeal], profile: UserProfile, targets: Targets) -> [PlannedMeal] {
        let recipes = day.compactMap { planned -> (Meal, Recipe)? in
            if let recipe = recipe(planned.recipeID), isAllowed(recipe, for: profile) { return (planned.meal, recipe) }
            return swaps(for: planned, on: day, profile: profile).first
                .flatMap { recipe($0.recipeID) }
                .map { (planned.meal, $0) }
        }
        return portions(recipes, of: Self.nutrients(targets))
    }

    /// Other recipes for the same meal with about the same calories and macros, best first.
    public func swaps(for planned: PlannedMeal, on day: [PlannedMeal], profile: UserProfile) -> [PlannedMeal] {
        let used = Set(day.map(\.recipeID)).union([planned.recipeID])
        return ranked(for: planned.meal, target: planned.nutrients, profile: profile)
            .filter { !used.contains($0.recipe.id) }
            .prefix(Self.swapCount)
            .map(\.planned)
    }

    /// A planned meal as one food, ready to log: one serving is the whole meal.
    public func food(for planned: PlannedMeal) -> Food? {
        let total = planned.items.reduce(0) { $0 + $1.grams }
        guard let recipe = recipe(planned.recipeID), total > 0 else { return nil }
        let found = Set(planned.items.flatMap { ingredients[$0.ingredient]?.allergens ?? [] })
        // Other portions are another food, so a saved favorite never changes.
        let amounts = planned.items.map { String(Int($0.grams.rounded())) }.joined(separator: "-")
        return Food(
            id: "recipe:\(recipe.id):\(amounts)",
            name: recipe.name,
            per100g: planned.nutrients.scaled(by: 100 / total),
            portions: [FoodPortion(label: "serving", grams: total)],
            allergens: Allergen.allCases.filter(found.contains)
        )
    }

    // MARK: Choosing

    private struct Ranked {
        let recipe: Recipe
        let planned: PlannedMeal
        let likes: Int
        let cost: Double
    }

    /// Good fits first, then foods the user likes, then id. Poor fits are sorted by how close they get.
    private func ranked(for meal: Meal, target: Nutrients, profile: UserProfile) -> [Ranked] {
        recipes
            .filter { $0.meals.contains(meal) && isAllowed($0, for: profile) }
            .map { recipe in
                let planned = fit(recipe, as: meal, to: target)
                let kcalMiss = abs(planned.nutrients.kcal - target.kcal) / max(target.kcal, 1)
                let proteinShort = max(0, target.protein - planned.nutrients.protein) / max(target.protein, 1)
                return Ranked(
                    recipe: recipe, planned: planned, likes: likes(recipe, profile), cost: 2 * kcalMiss + proteinShort
                )
            }
            .sorted { left, right in
                if left.planned.isGoodFit != right.planned.isGoodFit { return left.planned.isGoodFit }
                if !left.planned.isGoodFit, left.cost != right.cost { return left.cost < right.cost }
                if left.likes != right.likes { return left.likes > right.likes }
                return left.recipe.id < right.recipe.id
            }
    }

    /// The recipes the weeks rotate through. All good fits, or only liked ones once they fill `weeks` weeks.
    /// Poor fits only fill up what is missing for that.
    private static func pool(_ ranked: [Ranked], weeks: Int, perWeek: Int) -> [Ranked] {
        let needed = weeks * perWeek
        let good = ranked.filter(\.planned.isGoodFit)
        let liked = good.filter { $0.likes > 0 }
        if liked.count >= needed { return liked }
        return good.count >= needed ? good : Array(ranked.prefix(needed))
    }

    /// Fits every meal to its share, then lets each meal in turn make up for what the day still misses.
    private func portions(_ meals: [(Meal, Recipe)], of day: Nutrients) -> [PlannedMeal] {
        // Only the meals there are, so three meals still fill the day.
        let allShares = meals.reduce(0) { $0 + (Self.shares[$1.0] ?? 0) }
        var planned = meals.map { meal, recipe in
            fit(recipe, as: meal, to: day.scaled(by: (Self.shares[meal] ?? 0) / allShares))
        }
        for _ in 0..<2 {
            for index in planned.indices {
                let others = planned.indices.filter { $0 != index }.reduce(Nutrients.zero) { $0 + planned[$1].nutrients }
                let missing = Nutrients(
                    kcal: max(0, day.kcal - others.kcal), protein: max(0, day.protein - others.protein),
                    carbs: max(0, day.carbs - others.carbs), fat: max(0, day.fat - others.fat)
                )
                planned[index] = fit(meals[index].1, as: meals[index].0, to: missing)
            }
        }
        return planned
    }

    private static func nutrients(_ targets: Targets) -> Nutrients {
        Nutrients(
            kcal: Double(targets.calories), protein: Double(targets.proteinGrams),
            carbs: Double(targets.carbGrams), fat: Double(targets.fatGrams)
        )
    }
}
