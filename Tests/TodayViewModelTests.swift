// Tests/TodayViewModelTests.swift — Today shows and reads weights in the chosen unit, and saves kg.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct TodayViewModelTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private func makeModel(units: UnitSystem) throws -> AppModel {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: FakeHealth(), defaults: defaults, calendar: .current
        )
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180, startWeightKg: 80, goal: .buildMuscle, unitSystem: units, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        return model
    }

    @Test func poundsAreShownAndKilogramsAreSaved() async throws {
        let model = try makeModel(units: .imperial)
        let viewModel = TodayViewModel(model: model, now: { start })
        #expect(viewModel.trendWeightText == 176.4.formatted(.number.precision(.fractionLength(1))))
        #expect(viewModel.trendWeightUnit == "lb")
        viewModel.prepareEntry()
        #expect(viewModel.weightInput == "176.4")

        viewModel.weightInput = "165"
        #expect(await viewModel.logWeight())
        let saved = try #require(model.samples.last?.kg)
        #expect(abs(saved - 74.8427) < 0.001)
    }

    @Test func errorNamesTheRangeInTheChosenUnit() async throws {
        let pounds = TodayViewModel(model: try makeModel(units: .imperial), now: { start })
        pounds.weightInput = "900"
        #expect(await pounds.logWeight() == false)
        #expect(pounds.errorMessage?.contains("between 44 and 880 lb") == true)

        let kilograms = TodayViewModel(model: try makeModel(units: .metric), now: { start })
        kilograms.weightInput = "900"
        #expect(await kilograms.logWeight() == false)
        #expect(kilograms.errorMessage?.contains("between 20 and 400 kg") == true)
    }

    @Test func changingUnitsDoesNotRestartThePlan() throws {
        let model = try makeModel(units: .imperial)
        let later = start.addingTimeInterval(5 * 86_400)
        let viewModel = TodayViewModel(model: model, now: { later })
        var edited = try #require(model.profile)
        edited.unitSystem = .metric
        try model.updateProfile(edited, now: later)
        #expect(viewModel.dayNumber == 6)
        #expect(viewModel.trendWeightUnit == "kg")
        #expect(model.profile?.startWeightKg == 80)
    }

    // MARK: Food tiles

    @Test func foodTilesShowWhatIsLeftAndOver() throws {
        let model = try makeModel(units: .metric)
        let targets = try #require(model.targets(on: start))
        let viewModel = TodayViewModel(model: model, now: { self.start })

        #expect(viewModel.caloriesLeft == targets.calories)
        #expect(viewModel.proteinLeft == targets.proteinGrams)
        #expect(viewModel.calorieTileLabel == "Calories left")
        #expect(viewModel.proteinTileLabel == "Protein left")
        #expect(viewModel.calorieTileValue == targets.calories.formatted())
        #expect(viewModel.proteinTileValue == targets.proteinGrams.formatted())
        #expect(viewModel.calorieTargetCaption == "of \(targets.calories.formatted()) kcal per day")
        #expect(viewModel.proteinTargetCaption == "of \(targets.proteinGrams.formatted()) g per day")

        try model.quickAdd(
            name: "Lunch", nutrients: Nutrients(kcal: 500, protein: 40, carbs: 50, fat: 15),
            meal: .lunch, on: start, now: start
        )
        let left = targets.calories - 500
        #expect(viewModel.caloriesLeft == left)
        #expect(viewModel.calorieTileValue == left.formatted())
        #expect(viewModel.proteinLeft == targets.proteinGrams - 40)

        // Going over is shown as a plain number, never negative or alarming.
        try model.quickAdd(
            name: "Feast", nutrients: Nutrients(kcal: Double(left + 120), protein: 0, carbs: 0, fat: 0),
            meal: .dinner, on: start, now: start
        )
        #expect(viewModel.caloriesLeft == -120)
        #expect(viewModel.calorieTileLabel == "Calories over")
        #expect(viewModel.calorieTileValue == "120")
    }

    // MARK: Today's primary action

    @Test func logFoodBecomesPrimaryAfterWeighInAndWorkout() async throws {
        let model = try makeModel(units: .metric)
        let viewModel = TodayViewModel(model: model, now: { self.start })

        #expect(viewModel.showsLogFoodPrimary == false)
        #expect(viewModel.showsStartWorkout == false)

        try await model.logWeight(kg: 80, date: start)
        #expect(viewModel.showsLogFoodPrimary == false)
        #expect(viewModel.showsStartWorkout)

        try model.startWorkout(now: start)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 20, reps: 8), exerciseID: first.exerciseID, now: start)
        try model.finishWorkout(now: start.addingTimeInterval(1_800))

        #expect(viewModel.hasFinishedWorkoutToday)
        #expect(viewModel.showsStartWorkout == false)
        #expect(viewModel.showsLogFoodPrimary)
    }

    @Test func goalReachedCardKeepsLogFoodQuiet() async throws {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: FakeHealth(), defaults: defaults, calendar: .current
        )
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180, startWeightKg: 80, goal: .loseFat, targetWeightKg: 76, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        for offset in 0..<3 {
            try await model.logWeight(kg: 75.8, date: start.addingTimeInterval(Double(offset) * 86_400))
        }
        let today = start.addingTimeInterval(2 * 86_400)
        try model.startWorkout(now: today)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 20, reps: 8), exerciseID: first.exerciseID, now: today)
        try model.finishWorkout(now: today.addingTimeInterval(600))

        let viewModel = TodayViewModel(model: model, now: { today })
        #expect(viewModel.goalReached != nil)
        #expect(viewModel.hasFinishedWorkoutToday)
        #expect(viewModel.showsLogFoodPrimary == false)
    }
}
