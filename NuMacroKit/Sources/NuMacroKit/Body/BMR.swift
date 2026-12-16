// NuMacroKit/Sources/NuMacroKit/Body/BMR.swift — basal metabolic rate formulas in kcal per day.
import Foundation

public enum BMR {
    /// Mifflin-St Jeor, the default estimate when body fat is unknown.
    public static func mifflin(sex: Sex, weightKg: Double, heightCm: Double, age: Int) -> Double {
        let base = 10 * weightKg + 6.25 * heightCm - 5 * Double(age)
        switch sex {
        case .male:
            return base + 5
        case .female:
            return base - 161
        }
    }

    /// Fat-free mass in kg from total weight and body-fat percentage.
    public static func leanMass(weightKg: Double, bodyFatPercent: Double) -> Double {
        weightKg - weightKg * bodyFatPercent / 100
    }

    /// Katch-McArdle, used once a trusted body-fat value exists.
    public static func katch(leanMassKg: Double) -> Double {
        370 + 21.6 * leanMassKg
    }
}
