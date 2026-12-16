// NuMacroKit/Sources/NuMacroKit/Energy/Macros.swift — protein, fat and carb grams for a calorie target.
import Foundation

public enum Macros {
    /// Default grams of protein per kg of body weight when the profile does not override it.
    public static func defaultProteinPerKg(goal: Goal) -> Double {
        goal == .loseFat ? 2.0 : 1.8
    }

    public static func proteinGrams(weightKg: Double, proteinPerKg: Double) -> Int {
        max(0, UnitConverter.roundHalfUpInt(proteinPerKg * weightKg))
    }

    /// 27% of calories from fat, but never below the 0.6 g/kg fat floor.
    public static func fatGrams(calories: Int, weightKg: Double) -> Int {
        let fromCalories = UnitConverter.roundHalfUpInt(Double(calories) * 0.27 / 9)
        let floor = UnitConverter.roundHalfUpInt(0.6 * weightKg)
        return max(fromCalories, floor)
    }

    /// Lowers protein only when protein and fat alone would go over the calorie target (e.g. a low doctor cap).
    public static func fittedProteinGrams(_ proteinGrams: Int, calories: Int, fatGrams: Int) -> Int {
        min(proteinGrams, max(0, (calories - fatGrams * 9) / 4))
    }

    /// Carbs fill the calories left after protein and fat, never below zero.
    public static func carbGrams(calories: Int, proteinGrams: Int, fatGrams: Int) -> Int {
        let remaining = Double(calories) - Double(proteinGrams) * 4 - Double(fatGrams) * 9
        return max(0, UnitConverter.roundHalfUpInt(remaining / 4))
    }
}
