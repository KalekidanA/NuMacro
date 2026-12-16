// NuMacroKit/Sources/NuMacroKit/Energy/TDEE.swift — daily energy expenditure from lifestyle and planned training.
import Foundation

public enum TDEE {
    /// Activity multiplier for life outside the gym.
    public static func lifestyleFactor(_ lifestyle: Lifestyle) -> Double {
        switch lifestyle {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .active: return 1.725
        }
    }

    /// Average daily energy from the planned training program, so the gym is not double counted.
    public static func trainingEnergyPerDay(weightKg: Double, trainingHoursPerWeek: Double) -> Double {
        5 * weightKg * trainingHoursPerWeek / 7
    }

    /// Starting TDEE in kcal per day, rounded to the nearest 10.
    public static func estimate(
        bmr: Double,
        lifestyle: Lifestyle,
        weightKg: Double,
        trainingHoursPerWeek: Double
    ) -> Int {
        let raw = bmr * lifestyleFactor(lifestyle)
            + trainingEnergyPerDay(weightKg: weightKg, trainingHoursPerWeek: trainingHoursPerWeek)
        return UnitConverter.roundHalfUpInt(UnitConverter.roundToStep(raw, step: 10))
    }
}
