// NuMacroKit/Tests/NuMacroKitTests/DoctorLimitsTests.swift — every doctor limit changes what it names, and limits win.
import Foundation
import Testing
@testable import NuMacroKit

struct DoctorLimitsTests {
    private static let bundled = Result {
        MealPlanner(catalog: try RecipeCatalog.load(), foods: try FoodCatalog.load())
    }

    private func planner() throws -> MealPlanner { try Self.bundled.get() }

    private func profile(
        goal: Goal = .buildMuscle,
        pace: Pace = .standard,
        days: Int = 1,
        minutes: Int = 60,
        doctorLimits: DoctorLimits = .none
    ) -> UserProfile {
        let start = Date(timeIntervalSince1970: 1_780_000_000)
        return UserProfile(
            sex: .male,
            birthDate: start.addingTimeInterval(-30 * 365.25 * 86_400),
            heightCm: 180,
            startWeightKg: 80,
            experience: .returning,
            goal: goal,
            pace: pace,
            trainingDaysPerWeek: days,
            sessionMinutes: minutes,
            doctorLimits: doctorLimits,
            startDate: start
        )
    }

    private func targets(_ calories: Int, protein: Int, weightKg: Double = 80) -> Targets {
        Targets.make(
            tdee: calories, dailyChangeKcal: 0, calories: calories, weightKg: weightKg,
            proteinPerKg: Double(protein) / weightKg
        )
    }

    private func sodium(_ day: [PlannedMeal]) -> Double {
        day.reduce(0) { $0 + ($1.nutrients.sodiumMg ?? 0) }
    }

    private func bytes(_ week: [[PlannedMeal]]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(week)
    }

    // MARK: Each limit changes its output

    @Test func calorieLimitsChangeTargets() {
        let base = Targets.calories(tdee: 2600, dailyChangeKcal: 300, bmr: 1700, sex: .male)
        let capped = Targets.calories(
            tdee: 2600, dailyChangeKcal: 300, bmr: 1700, sex: .male,
            doctorLimits: DoctorLimits(maxCalories: 2000)
        )
        #expect(capped == 2000)
        #expect(capped < base)

        let withoutMinimum = Targets.calories(tdee: 1600, dailyChangeKcal: -600, bmr: 1200, sex: .female)
        let withMinimum = Targets.calories(
            tdee: 1600, dailyChangeKcal: -600, bmr: 1200, sex: .female,
            doctorLimits: DoctorLimits(minCalories: 1800)
        )
        #expect(withMinimum == 1800)
        #expect(withMinimum > withoutMinimum)
    }

    @Test func sessionLengthLimitShortensTheWorkout() throws {
        let catalog = try ExerciseCatalog.load()
        let hour = ProgramBuilder.make(profile: profile(days: 1, minutes: 60), catalog: catalog)
        var person = profile(days: 1, minutes: 60)
        person.doctorLimits = DoctorLimits(maxSessionMinutes: 30)
        let half = ProgramBuilder.make(profile: person, catalog: catalog)
        #expect(person.trainingHoursPerWeek == 0.5)
        #expect(hour.days.first?.exercises.count == 6)
        #expect(half.days.first?.exercises.count == 3)
    }

    @Test func heavyLiftingLimitRemovesHeavyExercises() throws {
        let catalog = try ExerciseCatalog.load()
        let all = ExerciseFilter.allowed(catalog, for: profile())
        var person = profile()
        person.doctorLimits = DoctorLimits(avoidHeavyLifting: true)
        let allowed = ExerciseFilter.allowed(catalog, for: person)
        #expect(all.contains { $0.isHeavy })
        #expect(allowed.count < all.count)
        #expect(allowed.allSatisfy { !$0.isHeavy })
        for day in ProgramBuilder.make(profile: person, catalog: catalog).days {
            for planned in day.exercises {
                let exercise = try #require(catalog.first { $0.id == planned.exerciseID })
                #expect(!exercise.isHeavy)
            }
        }
    }

    @Test func highImpactLimitRemovesImpacts() throws {
        // The bundled catalog has no high-impact moves yet, so add one to check the filter.
        let jump = Exercise(
            id: "test-jump", name: "Test jump", pattern: .squat, primary: .quads,
            loadType: .bodyweight, equipment: [.fullGym, .homeDumbbells], isCompound: true,
            isHighImpact: true, cue: "Test."
        )
        let catalog = try ExerciseCatalog.load() + [jump]
        let all = ExerciseFilter.allowed(catalog, for: profile())
        var person = profile()
        person.doctorLimits = DoctorLimits(avoidHighImpact: true)
        let allowed = ExerciseFilter.allowed(catalog, for: person)
        #expect(all.contains { $0.isHighImpact })
        #expect(allowed.count < all.count)
        #expect(allowed.allSatisfy { !$0.isHighImpact })
        for day in ProgramBuilder.make(profile: person, catalog: catalog).days {
            for planned in day.exercises {
                let exercise = try #require(catalog.first { $0.id == planned.exerciseID })
                #expect(!exercise.isHighImpact)
            }
        }
    }

    @Test func sodiumLimitChangesTheMealPlan() throws {
        let planner = try planner()
        let plan = targets(2_200, protein: 150)
        let base = planner.week(0, profile: profile(), targets: plan)
        #expect(base.contains { sodium($0) > 1_500 })

        var limited = profile()
        limited.doctorLimits = DoctorLimits(sodiumLimitMg: 1_500)
        for week in 0..<4 {
            let days = planner.week(week, profile: limited, targets: plan)
            #expect(days.count == 7)
            for day in days {
                #expect(day.map(\.meal) == Meal.allCases)
                #expect(sodium(day) <= 1_500, "\(day.map(\.recipeID)) \(sodium(day)) mg")
                #expect(abs(day.reduce(0) { $0 + $1.nutrients.kcal } - 2_200) <= 2_200 * 0.05)
            }
            #expect(days != planner.week(week, profile: profile(), targets: plan))
        }
    }

    @Test func daysAlreadyUnderTheSodiumLimitKeepTheirRecipes() throws {
        let planner = try planner()
        let plan = targets(2_200, protein: 150)
        let base = planner.week(0, profile: profile(), targets: plan)
        var generous = profile()
        generous.doctorLimits = DoctorLimits(sodiumLimitMg: 100_000)
        let withLimit = planner.week(0, profile: generous, targets: plan)
        #expect(withLimit == base)
        #expect(try bytes(withLimit) == bytes(base))
    }

    @Test func noSodiumLimitIsUnchanged() throws {
        let mealPlanner = try planner()
        let plan = targets(2_200, protein: 150)
        let none = mealPlanner.week(0, profile: profile(doctorLimits: .none), targets: plan)
        let empty = mealPlanner.week(0, profile: profile(doctorLimits: DoctorLimits()), targets: plan)
        #expect(try bytes(none) == bytes(empty))
        // Same input always gives the same bytes.
        let again = try planner().week(0, profile: profile(), targets: plan)
        #expect(try bytes(none) == bytes(again))
    }

    @Test func aLimitNothingCanMeetStillShowsThePlan() throws {
        let planner = try planner()
        let plan = targets(2_200, protein: 150)
        var impossible = profile()
        impossible.doctorLimits = DoctorLimits(sodiumLimitMg: 1)
        let days = planner.week(0, profile: impossible, targets: plan)
        #expect(days.count == 7)
        for day in days {
            #expect(day.map(\.meal) == Meal.allCases)
            #expect(abs(day.reduce(0) { $0 + $1.nutrients.kcal } - 2_200) <= 2_200 * 0.05)
            let base = planner.week(0, profile: profile(), targets: plan)
            #expect(sodium(day) <= sodium(base[0]) * 1.5)
        }
    }

    // MARK: A doctor cap wins

    @Test func calorieCapBeatsEveryGoalAndPace() {
        for goal in Goal.allCases {
            for pace in Pace.allCases {
                let capped = profile(goal: goal, pace: pace, doctorLimits: DoctorLimits(maxCalories: 1_500))
                let targets = Targets.make(profile: capped, weightKg: 80, bmr: 1_780)
                #expect(targets.calories == 1_500, "\(goal) \(pace)")
                let uncapped = Targets.make(profile: profile(goal: goal, pace: pace), weightKg: 80, bmr: 1_780)
                #expect(uncapped.calories >= 1_500)
            }
        }
        // The cap also wins over the safety floor.
        let low = Targets.calories(
            tdee: 2600, dailyChangeKcal: 300, bmr: 1700, sex: .male,
            doctorLimits: DoctorLimits(maxCalories: 1200)
        )
        #expect(low == 1200)
    }
}
