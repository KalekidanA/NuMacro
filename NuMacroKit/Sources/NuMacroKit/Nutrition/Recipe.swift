// NuMacroKit/Sources/NuMacroKit/Nutrition/Recipe.swift — a simple meal for one, before its portions are fitted to a person.
import Foundation

public struct RecipeItem: Codable, Sendable, Equatable {
    /// An `Ingredient` id.
    public var ingredient: String
    /// For one serving on a day of about 2,200 kcal.
    public var grams: Double
    /// The same for everyone, like the oil in the pan.
    public var isFixed: Bool

    public init(ingredient: String, grams: Double, isFixed: Bool = false) {
        self.ingredient = ingredient
        self.grams = grams
        self.isFixed = isFixed
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        ingredient = try values.decode(String.self, forKey: .ingredient)
        grams = try values.decode(Double.self, forKey: .grams)
        isFixed = try values.decodeIfPresent(Bool.self, forKey: .isFixed) ?? false
    }
}

public struct Recipe: Codable, Sendable, Equatable, Identifiable {
    /// Kebab-case.
    public var id: String
    public var name: String
    public var meals: [Meal]
    public var items: [RecipeItem]
    /// Short, without amounts, because those differ per person.
    public var steps: [String]
    public var minutes: Int
    /// Days it keeps in the fridge once cooked. 0 means eat it fresh.
    public var keepsDays: Int

    public init(
        id: String, name: String, meals: [Meal], items: [RecipeItem], steps: [String], minutes: Int, keepsDays: Int = 0
    ) {
        self.id = id
        self.name = name
        self.meals = meals
        self.items = items
        self.steps = steps
        self.minutes = minutes
        self.keepsDays = keepsDays
    }
}

/// One ingredient of a planned meal, with this person's amount.
public struct PlannedItem: Codable, Sendable, Equatable {
    public var ingredient: String
    public var grams: Double

    public init(ingredient: String, grams: Double) {
        self.ingredient = ingredient
        self.grams = grams
    }
}

/// A recipe with portions fitted to a person.
public struct PlannedMeal: Codable, Sendable, Equatable {
    public var meal: Meal
    public var recipeID: String
    public var items: [PlannedItem]
    public var nutrients: Nutrients
    /// What the portions were fitted to.
    public var target: Nutrients

    public init(meal: Meal, recipeID: String, items: [PlannedItem], nutrients: Nutrients, target: Nutrients) {
        self.meal = meal
        self.recipeID = recipeID
        self.items = items
        self.nutrients = nutrients
        self.target = target
    }

    /// Within 10% of the calories, with at least 85% of the protein.
    public var isGoodFit: Bool {
        abs(nutrients.kcal - target.kcal) <= target.kcal * 0.1 && nutrients.protein >= target.protein * 0.85
    }
}
