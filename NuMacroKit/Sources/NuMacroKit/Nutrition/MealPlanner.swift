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
    /// A meal nothing is allowed for is left out. With a sodium limit, days over it are planned with
    /// the lowest-sodium good fits first (plan 2.13).
    public func week(_ weekIndex: Int, profile: UserProfile, targets: Targets) -> [[PlannedMeal]] {
        let day = Self.nutrients(targets)
        var rankings: [Meal: [Ranked]] = [:]
        for meal in Meal.allCases {
            rankings[meal] = ranked(for: meal, target: day.scaled(by: Self.shares[meal] ?? 0), profile: profile)
        }
        let planned = plannedWeek(weekIndex, rankings: rankings, of: day, preferLiked: true)
        guard let limit = profile.doctorLimits.sodiumLimitMg, limit > 0 else { return planned }
        let maxSodium = Double(limit)
        guard planned.contains(where: { Self.sodium($0) > maxSodium }) else { return planned }
        let lowRankings = rankings.mapValues { lowSodiumOrder($0) }
        let low = plannedWeek(weekIndex, rankings: lowRankings, of: day, preferLiked: false)
        return planned.indices.map { index in
            let base = planned[index]
            guard Self.sodium(base) > maxSodium else { return base }
            let candidate = low[index]
            guard Self.sodium(candidate) > maxSodium else { return candidate }
            return lowestSodiumDay(like: candidate, rankings: rankings, of: day)
        }
    }

    private func plannedWeek(
        _ weekIndex: Int, rankings: [Meal: [Ranked]], of day: Nutrients, preferLiked: Bool
    ) -> [[PlannedMeal]] {
        var picks: [Meal: [Recipe]] = [:]
        var taken: Set<String> = []
        for meal in Meal.allCases {
            let count = Self.recipesPerWeek[meal] ?? 1
            let ranked = rankings[meal] ?? []
            // Lunch and dinner share recipes, so a week doesn't use one for both unless there is no other.
            let fresh = ranked.filter { !taken.contains($0.recipe.id) }
            let pool = Self.pool(
                fresh.isEmpty ? ranked : fresh, weeks: 2, perWeek: count, preferLiked: preferLiked
            )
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

    /// Good fits first, then by sodium, keeping the original order for ties.
    private func lowSodiumOrder(_ ranked: [Ranked]) -> [Ranked] {
        ranked.enumerated().sorted { left, right in
            let leftGood = left.element.planned.isGoodFit
            let rightGood = right.element.planned.isGoodFit
            if leftGood != rightGood { return leftGood }
            let leftSodium = Self.nutrientSodium(left.element.planned.nutrients)
            let rightSodium = Self.nutrientSodium(right.element.planned.nutrients)
            if leftSodium != rightSodium { return leftSodium < rightSodium }
            return left.offset < right.offset
        }.map(\.element)
    }

    /// The lowest-sodium good fit for each meal of the day, without repeating a recipe unless there is no other.
    private func lowestSodiumDay(
        like meals: [PlannedMeal], rankings: [Meal: [Ranked]], of day: Nutrients
    ) -> [PlannedMeal] {
        var used: Set<String> = []
        var chosen: [(Meal, Recipe)] = []
        for planned in meals {
            let ordered = lowSodiumOrder(rankings[planned.meal] ?? [])
            let good = ordered.filter(\.planned.isGoodFit)
            let pool = good.isEmpty ? ordered : good
            guard let pick = pool.first(where: { !used.contains($0.recipe.id) }) ?? pool.first else { continue }
            used.insert(pick.recipe.id)
            chosen.append((planned.meal, pick.recipe))
        }
        return portions(chosen, of: day)
    }

    private static func sodium(_ day: [PlannedMeal]) -> Double {
        day.reduce(0) { $0 + ($1.nutrients.sodiumMg ?? 0) }
    }

    private static func nutrientSodium(_ nutrients: Nutrients) -> Double {
        nutrients.sodiumMg ?? 0
    }

    /// The same recipes with portions for new targets. Recipes that no longer fit the diet or allergies are
    /// replaced by their best swap. Meals in `kept` (already logged) stay as they are, and the others fill what is left.
    public func updated(
        _ day: [PlannedMeal], keeping kept: [PlannedMeal] = [], profile: UserProfile, targets: Targets
    ) -> [PlannedMeal] {
        var open = day
        for planned in day where !isAllowed(planned, for: profile) {
            guard let index = open.firstIndex(of: planned) else { continue }
            // Against the meals chosen so far, so two replacements on a day are never the same recipe.
            if let swap = swaps(for: planned, on: kept + open, profile: profile).first {
                open[index] = swap
            } else {
                open.remove(at: index)
            }
        }
        let goal = Self.nutrients(targets)
        let eaten = kept.reduce(Nutrients.zero) { $0 + $1.nutrients }
        let fitted = portions(
            open.compactMap { planned in recipe(planned.recipeID).map { (planned.meal, $0) } },
            of: Self.missing(from: goal, after: eaten)
        )
        let meals = kept + fitted
        return Meal.allCases.flatMap { meal in meals.filter { $0.meal == meal } }
    }

    /// False when the recipe breaks a diet or allergy, or no longer exists.
    func isAllowed(_ planned: PlannedMeal, for profile: UserProfile) -> Bool {
        recipe(planned.recipeID).map { isAllowed($0, for: profile) } ?? false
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
    /// Poor fits only fill up what is missing for that. With a sodium limit, `preferLiked` is false so the
    /// lowest-sodium good fits come first instead of liked ones.
    private static func pool(_ ranked: [Ranked], weeks: Int, perWeek: Int, preferLiked: Bool = true) -> [Ranked] {
        let needed = weeks * perWeek
        let good = ranked.filter(\.planned.isGoodFit)
        if preferLiked {
            let liked = good.filter { $0.likes > 0 }
            if liked.count >= needed { return liked }
        }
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
                let missing = Self.missing(from: day, after: others)
                planned[index] = fit(meals[index].1, as: meals[index].0, to: missing)
            }
        }
        return planned
    }

    private static func missing(from day: Nutrients, after eaten: Nutrients) -> Nutrients {
        Nutrients(
            kcal: max(0, day.kcal - eaten.kcal), protein: max(0, day.protein - eaten.protein),
            carbs: max(0, day.carbs - eaten.carbs), fat: max(0, day.fat - eaten.fat)
        )
    }

    private static func nutrients(_ targets: Targets) -> Nutrients {
        Nutrients(
            kcal: Double(targets.calories), protein: Double(targets.proteinGrams),
            carbs: Double(targets.carbGrams), fat: Double(targets.fatGrams)
        )
    }
}
