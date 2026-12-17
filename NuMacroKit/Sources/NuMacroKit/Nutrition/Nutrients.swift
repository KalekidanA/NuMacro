// NuMacroKit/Sources/NuMacroKit/Nutrition/Nutrients.swift — calories and nutrients for an amount of food.
import Foundation

/// Grams, except `kcal` and `sodiumMg`. Never rounded here: round only when showing.
public struct Nutrients: Codable, Sendable, Equatable {
    public var kcal: Double
    public var protein: Double
    public var carbs: Double
    public var fat: Double
    /// Nil means unknown, which is not the same as none.
    public var fiber: Double?
    public var sugar: Double?
    public var saturatedFat: Double?
    public var sodiumMg: Double?

    public init(
        kcal: Double, protein: Double, carbs: Double, fat: Double,
        fiber: Double? = nil, sugar: Double? = nil, saturatedFat: Double? = nil, sodiumMg: Double? = nil
    ) {
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.fiber = fiber
        self.sugar = sugar
        self.saturatedFat = saturatedFat
        self.sodiumMg = sodiumMg
    }

    public static let zero = Nutrients(
        kcal: 0, protein: 0, carbs: 0, fat: 0, fiber: 0, sugar: 0, saturatedFat: 0, sodiumMg: 0
    )

    /// Unknown values stay unknown.
    public func scaled(by factor: Double) -> Nutrients {
        Nutrients(
            kcal: kcal * factor, protein: protein * factor, carbs: carbs * factor, fat: fat * factor,
            fiber: fiber.map { $0 * factor }, sugar: sugar.map { $0 * factor },
            saturatedFat: saturatedFat.map { $0 * factor }, sodiumMg: sodiumMg.map { $0 * factor }
        )
    }

    /// Unknown values count as 0 in a sum.
    public static func + (left: Nutrients, right: Nutrients) -> Nutrients {
        Nutrients(
            kcal: left.kcal + right.kcal, protein: left.protein + right.protein,
            carbs: left.carbs + right.carbs, fat: left.fat + right.fat,
            fiber: (left.fiber ?? 0) + (right.fiber ?? 0), sugar: (left.sugar ?? 0) + (right.sugar ?? 0),
            saturatedFat: (left.saturatedFat ?? 0) + (right.saturatedFat ?? 0),
            sodiumMg: (left.sodiumMg ?? 0) + (right.sodiumMg ?? 0)
        )
    }
}
