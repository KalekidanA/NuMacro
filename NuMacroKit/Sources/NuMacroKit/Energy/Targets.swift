// NuMacroKit/Sources/NuMacroKit/Energy/Targets.swift — daily calorie and macro targets with safety floors and doctor limits.
import Foundation

public struct Targets: Sendable, Equatable {
    public let tdee: Int
    public let dailyChangeKcal: Double
    public let calories: Int
    public let proteinGrams: Int
    public let fatGrams: Int
    public let carbGrams: Int

    /// Calories as eaten: 4 per gram of protein and carbs, 9 per gram of fat.
    public var totalKcal: Int {
        proteinGrams * 4 + carbGrams * 4 + fatGrams * 9
    }

    public init(
        tdee: Int,
        dailyChangeKcal: Double,
        calories: Int,
        proteinGrams: Int,
        fatGrams: Int,
        carbGrams: Int
    ) {
        self.tdee = tdee
        self.dailyChangeKcal = dailyChangeKcal
        self.calories = calories
        self.proteinGrams = proteinGrams
        self.fatGrams = fatGrams
        self.carbGrams = carbGrams
    }

    /// Hard floor: never below BMR x 1.1 or the sex-based minimum.
    public static func minimumCalories(bmr: Double, sex: Sex) -> Int {
        let sexFloor: Double = sex == .male ? 1500 : 1200
        return UnitConverter.roundHalfUpInt(max(bmr * 1.1, sexFloor))
    }

    /// TDEE plus the goal change, rounded to the nearest 10, then clamped to the floor and any doctor cap.
    public static func calories(
        tdee: Int,
        dailyChangeKcal: Double,
        bmr: Double,
        sex: Sex,
        doctorLimits: DoctorLimits = .none
    ) -> Int {
        var value = UnitConverter.roundHalfUpInt(
            UnitConverter.roundToStep(Double(tdee) + dailyChangeKcal, step: 10)
        )
        let floor = minimumCalories(bmr: bmr, sex: sex)
        if value < floor {
            value = floor
        }
        if let cap = doctorLimits.maxCalories {
            value = min(value, cap)
        }
        return value
    }

    /// Builds the full macro set for a calorie target and body weight.
    public static func make(
        tdee: Int,
        dailyChangeKcal: Double,
        calories: Int,
        weightKg: Double,
        proteinPerKg: Double
    ) -> Targets {
        let protein = Macros.proteinGrams(weightKg: weightKg, proteinPerKg: proteinPerKg)
        let fat = Macros.fatGrams(calories: calories, weightKg: weightKg)
        let carbs = Macros.carbGrams(calories: calories, proteinGrams: protein, fatGrams: fat)
        return Targets(
            tdee: tdee,
            dailyChangeKcal: dailyChangeKcal,
            calories: calories,
            proteinGrams: protein,
            fatGrams: fat,
            carbGrams: carbs
        )
    }

    /// Computes all daily targets from a profile, current weight and BMR.
    public static func make(profile: UserProfile, weightKg: Double, bmr: Double) -> Targets {
        let tdee = TDEE.estimate(
            bmr: bmr,
            lifestyle: profile.lifestyle,
            weightKg: weightKg,
            trainingHoursPerWeek: profile.trainingHoursPerWeek
        )
        let percent = GoalRate.weeklyPercent(
            goal: profile.goal,
            pace: profile.pace,
            experience: profile.experience
        )
        let change = GoalRate.dailyChangeKcal(weightKg: weightKg, weeklyPercent: percent, goal: profile.goal)
        let calories = calories(
            tdee: tdee,
            dailyChangeKcal: change,
            bmr: bmr,
            sex: profile.sex,
            doctorLimits: profile.doctorLimits
        )
        let proteinPerKg = profile.proteinPerKg ?? Macros.defaultProteinPerKg(goal: profile.goal)
        return make(
            tdee: tdee,
            dailyChangeKcal: change,
            calories: calories,
            weightKg: weightKg,
            proteinPerKg: proteinPerKg
        )
    }
}
