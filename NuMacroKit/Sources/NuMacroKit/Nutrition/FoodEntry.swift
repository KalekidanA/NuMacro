// NuMacroKit/Sources/NuMacroKit/Nutrition/FoodEntry.swift — one logged food, and what a day of them adds up to.
import Foundation

/// The targets that applied on a day, kept with the log so later plan changes don't rewrite history.
public struct DayTarget: Codable, Sendable, Equatable {
    public var calories: Int
    public var proteinGrams: Int

    public init(calories: Int, proteinGrams: Int) {
        self.calories = calories
        self.proteinGrams = proteinGrams
    }
}

public struct FoodEntry: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var loggedAt: Date
    public var meal: Meal
    public var name: String
    /// The entry's own copy of the food. Nil for a quick add.
    public var food: Food?
    public var amount: FoodAmount?
    /// Saved with the entry, so it never changes when the food does.
    public var nutrients: Nutrients
    public var target: DayTarget

    public init(
        id: UUID, loggedAt: Date, meal: Meal, name: String, food: Food? = nil, amount: FoodAmount? = nil,
        nutrients: Nutrients, target: DayTarget
    ) {
        self.id = id
        self.loggedAt = loggedAt
        self.meal = meal
        self.name = name
        self.food = food
        self.amount = amount
        self.nutrients = nutrients
        self.target = target
    }
}

/// One day's total, with the target from that day's last entry.
public struct DayIntake: Codable, Sendable, Equatable {
    public var day: Date
    public var kcal: Double
    public var proteinGrams: Double
    public var target: DayTarget

    public init(day: Date, kcal: Double, proteinGrams: Double, target: DayTarget) {
        self.day = day
        self.kcal = kcal
        self.proteinGrams = proteinGrams
        self.target = target
    }
}
