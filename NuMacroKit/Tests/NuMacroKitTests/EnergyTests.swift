// NuMacroKit/Tests/NuMacroKitTests/EnergyTests.swift — exact checks for TDEE, goal rate, calories and macros.
import Foundation
import Testing
@testable import NuMacroKit

private let tolerance = 1e-9

@Test func tdeeExample() {
    let tdee = TDEE.estimate(
        bmr: 1780,
        lifestyle: .light,
        weightKg: 80,
        trainingHoursPerWeek: 4
    )
    #expect(tdee == 2680)
}

@Test func buildMuscleStandardExample() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    let birth = calendar.date(from: DateComponents(year: 1996, month: 6, day: 15)) ?? .distantPast
    let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? .distantPast

    let profile = UserProfile(
        sex: .male,
        birthDate: birth,
        heightCm: 180,
        startWeightKg: 80,
        lifestyle: .light,
        experience: .beginner,
        goal: .buildMuscle,
        pace: .standard,
        trainingDaysPerWeek: 4,
        sessionMinutes: 60,
        startDate: start
    )

    let targets = Targets.make(profile: profile, weightKg: 80, bmr: 1780)
    #expect(targets.tdee == 2680)
    #expect(abs(targets.dailyChangeKcal - 440) < tolerance)
    #expect(targets.calories == 3120)
    #expect(targets.proteinGrams == 144)
    #expect(targets.fatGrams == 94)
    #expect(targets.carbGrams == 425)
    #expect(targets.totalKcal == 3122)
}

@Test func loseFatStandardExample() {
    let tdee = TDEE.estimate(bmr: 1780, lifestyle: .light, weightKg: 80, trainingHoursPerWeek: 4)
    let percent = GoalRate.weeklyPercent(goal: .loseFat, pace: .standard, experience: .beginner)
    #expect(abs(percent - 0.75) < tolerance)

    let change = GoalRate.dailyChangeKcal(weightKg: 80, weeklyPercent: percent, goal: .loseFat)
    #expect(abs(change - (-660)) < tolerance)

    let calories = Targets.calories(tdee: tdee, dailyChangeKcal: change, bmr: 1780, sex: .male)
    #expect(calories == 2020)

    let targets = Targets.make(
        tdee: tdee,
        dailyChangeKcal: change,
        calories: calories,
        weightKg: 80,
        proteinPerKg: Macros.defaultProteinPerKg(goal: .loseFat)
    )
    #expect(targets.proteinGrams == 160)
    #expect(targets.fatGrams == 61)
    #expect(targets.carbGrams == 208)
    #expect(targets.totalKcal == 2021)
}

@Test func floorHitsFemaleMinimum() {
    let bmr = BMR.mifflin(sex: .female, weightKg: 45, heightCm: 155, age: 45)
    let tdee = TDEE.estimate(bmr: bmr, lifestyle: .sedentary, weightKg: 45, trainingHoursPerWeek: 0)
    #expect(tdee == 1240)

    let percent = GoalRate.weeklyPercent(goal: .loseFat, pace: .faster, experience: .beginner)
    #expect(abs(percent - 1.0) < tolerance)

    let change = GoalRate.dailyChangeKcal(weightKg: 45, weeklyPercent: percent, goal: .loseFat)
    #expect(abs(change - (-495)) < tolerance)

    let calories = Targets.calories(tdee: tdee, dailyChangeKcal: change, bmr: bmr, sex: .female)
    #expect(calories == 1200)
}

@Test func paceScalesMuscleGain() {
    #expect(abs(GoalRate.weeklyPercent(goal: .buildMuscle, pace: .slower, experience: .beginner) - 0.375) < tolerance)
    #expect(abs(GoalRate.weeklyPercent(goal: .buildMuscle, pace: .faster, experience: .beginner) - 0.625) < tolerance)
    #expect(abs(GoalRate.weeklyPercent(goal: .buildMuscle, pace: .standard, experience: .experienced) - 0.25) < tolerance)
}

@Test func changeClamps() {
    // A steep surplus is capped at +500.
    #expect(abs(GoalRate.dailyChangeKcal(weightKg: 120, weeklyPercent: 1.0, goal: .buildMuscle) - 500) < tolerance)
    // A small surplus is raised to +100.
    #expect(abs(GoalRate.dailyChangeKcal(weightKg: 50, weeklyPercent: 0.05, goal: .strength) - 100) < tolerance)
    // A steep deficit is capped at -1000.
    #expect(abs(GoalRate.dailyChangeKcal(weightKg: 150, weeklyPercent: 1.0, goal: .loseFat) - (-1000)) < tolerance)
    // Maintain and recomp hold steady.
    #expect(GoalRate.dailyChangeKcal(weightKg: 80, weeklyPercent: 0, goal: .maintain) == 0)
    #expect(GoalRate.dailyChangeKcal(weightKg: 80, weeklyPercent: 0, goal: .recomp) == 0)
}

@Test func doctorCapOverridesCalories() {
    let limits = DoctorLimits(maxCalories: 1800)
    let calories = Targets.calories(
        tdee: 2680,
        dailyChangeKcal: 440,
        bmr: 1780,
        sex: .male,
        doctorLimits: limits
    )
    #expect(calories == 1800)
}
