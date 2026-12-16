// NuMacroKit/Sources/NuMacroKit/Energy/Targets.swift — daily calorie and macro targets with safety floors and doctor limits.
import Foundation

public struct Targets: Sendable, Equatable {
    public let tdee: Int
    public let dailyChangeKcal: Double
    /// Weekly adjuster offset included in `calories`.
    public let offsetKcal: Int
    public let calories: Int
    public let proteinGrams: Int
    public let fatGrams: Int
    public let carbGrams: Int

    /// Calories as eaten: 4 per gram of protein and carbs, 9 per gram of fat.
    public var totalKcal: Int {
        proteinGrams * 4 + carbGrams * 4 + fatGrams * 9
    }

    /// Signed kg per week these calories should produce, after floors and doctor limits.
    /// Use this for the adjuster and projections, not the goal rate, so nothing is overpromised.
    /// The offset corrects the expenditure estimate, so it doesn't count as planned change.
    public var plannedKgPerWeek: Double {
        Double(calories - tdee - offsetKcal) * 7 / 7700
    }

    public init(
        tdee: Int,
        dailyChangeKcal: Double,
        offsetKcal: Int = 0,
        calories: Int,
        proteinGrams: Int,
        fatGrams: Int,
        carbGrams: Int
    ) {
        self.tdee = tdee
        self.dailyChangeKcal = dailyChangeKcal
        self.offsetKcal = offsetKcal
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

    /// TDEE plus the goal change and weekly offset, rounded to the nearest 10, then raised to the floor
    /// and any doctor minimum. A doctor cap is applied last and always wins.
    public static func calories(
        tdee: Int,
        dailyChangeKcal: Double,
        offsetKcal: Int = 0,
        bmr: Double,
        sex: Sex,
        doctorLimits: DoctorLimits = .none
    ) -> Int {
        var value = UnitConverter.roundHalfUpInt(
            UnitConverter.roundToStep(Double(tdee + offsetKcal) + dailyChangeKcal, step: 10)
        )
        let floor = max(minimumCalories(bmr: bmr, sex: sex), doctorLimits.minCalories ?? 0)
        value = max(value, floor)
        if let cap = doctorLimits.maxCalories {
            value = min(value, cap)
        }
        return value
    }

    /// Builds the full macro set for a calorie target and body weight.
    public static func make(
        tdee: Int,
        dailyChangeKcal: Double,
        offsetKcal: Int = 0,
        calories: Int,
        weightKg: Double,
        proteinPerKg: Double
    ) -> Targets {
        let fat = Macros.fatGrams(calories: calories, weightKg: weightKg)
        let protein = Macros.fittedProteinGrams(
            Macros.proteinGrams(weightKg: weightKg, proteinPerKg: proteinPerKg),
            calories: calories,
            fatGrams: fat
        )
        let carbs = Macros.carbGrams(calories: calories, proteinGrams: protein, fatGrams: fat)
        return Targets(
            tdee: tdee,
            dailyChangeKcal: dailyChangeKcal,
            offsetKcal: offsetKcal,
            calories: calories,
            proteinGrams: protein,
            fatGrams: fat,
            carbGrams: carbs
        )
    }

    /// The app's entry point: all daily targets for a day. `weightKg` is the current trend weight
    /// (or the start weight before any weigh-in) and `offsetKcal` the latest weekly adjustment.
    public static func make(
        profile: UserProfile,
        weightKg: Double,
        offsetKcal: Int = 0,
        on date: Date,
        calendar: Calendar = .current
    ) -> Targets {
        let bmr = BMR.estimate(profile: profile, weightKg: weightKg, on: date, calendar: calendar)
        return make(profile: profile, weightKg: weightKg, bmr: bmr, offsetKcal: offsetKcal)
    }

    /// Computes all daily targets from a profile, current weight and a known BMR.
    public static func make(
        profile: UserProfile,
        weightKg: Double,
        bmr: Double,
        offsetKcal: Int = 0
    ) -> Targets {
        let tdee = TDEE.estimate(
            bmr: bmr,
            lifestyle: profile.lifestyle,
            weightKg: weightKg,
            trainingHoursPerWeek: profile.trainingHoursPerWeek
        )
        let percent = GoalRate.weeklyPercent(profile: profile)
        let change = GoalRate.dailyChangeKcal(weightKg: weightKg, weeklyPercent: percent, goal: profile.goal)
        let calories = calories(
            tdee: tdee,
            dailyChangeKcal: change,
            offsetKcal: offsetKcal,
            bmr: bmr,
            sex: profile.sex,
            doctorLimits: profile.doctorLimits
        )
        let proteinPerKg = profile.proteinPerKg ?? Macros.defaultProteinPerKg(goal: profile.goal)
        return make(
            tdee: tdee,
            dailyChangeKcal: change,
            offsetKcal: offsetKcal,
            calories: calories,
            weightKg: weightKg,
            proteinPerKg: proteinPerKg
        )
    }
}
