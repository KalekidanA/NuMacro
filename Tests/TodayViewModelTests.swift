// Tests/TodayViewModelTests.swift — Today shows and reads weights in the chosen unit, and saves kg.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct TodayViewModelTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private func makeModel(units: UnitSystem, health: FakeHealth = FakeHealth()) throws -> AppModel {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: health, defaults: defaults, calendar: .current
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

    @Test func primaryActionFollowsTheOrder() async throws {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let empty = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: FakeHealth(), defaults: defaults, calendar: .current
        )
        #expect(TodayViewModel(model: empty, now: { self.start }).primaryAction == .finishOnboarding)

        let model = try makeModel(units: .metric)
        let viewModel = TodayViewModel(model: model, now: { self.start })
        #expect(viewModel.primaryAction == .weighIn)

        try await model.logWeight(kg: 80, date: start)
        #expect(viewModel.primaryAction == .startWorkout)

        try model.startWorkout(now: start)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 20, reps: 8), exerciseID: first.exerciseID, now: start)
        try model.finishWorkout(now: start.addingTimeInterval(1_800))
        #expect(viewModel.primaryAction == .logNextMeal)

        let target = try #require(model.dayTarget(on: start, now: start))
        try model.quickAdd(
            name: "Full day",
            nutrients: Nutrients(
                kcal: Double(target.calories), protein: Double(target.proteinGrams), carbs: 0, fat: 0
            ),
            meal: .lunch, on: start, now: start
        )
        #expect(viewModel.primaryAction == .setForToday)
    }

    // MARK: Weight entry

    @Test func weightEntryPreFillsTheLastWeighIn() async throws {
        let model = try makeModel(units: .metric)
        let viewModel = TodayViewModel(model: model, now: { self.start })
        viewModel.prepareEntry()
        #expect(viewModel.weightInput == "80")
        #expect(viewModel.entryCaption.contains("in kg"))

        try await model.logWeight(kg: 79.2, date: start.addingTimeInterval(86_400))
        let tomorrow = start.addingTimeInterval(86_400)
        let next = TodayViewModel(model: model, now: { tomorrow })
        next.prepareEntry()
        #expect(next.weightInput == "79.2")
        #expect(next.entryCaption.contains("last weigh-in"))
    }

    // MARK: Tile explanations

    @Test func everyTileExplanationIsOnePlainSentence() throws {
        let model = try makeModel(units: .metric)
        let viewModel = TodayViewModel(model: model, now: { self.start })
        for text in [viewModel.calorieExplanation, viewModel.proteinExplanation, viewModel.trendWeightExplanation] {
            #expect(!text.isEmpty)
            #expect(text.hasSuffix("."))
            #expect(!text.contains("—"))
        }
        #expect(viewModel.calorieExplanation.contains("estimated from your body"))
        #expect(viewModel.proteinExplanation.contains("g for every kg"))
        #expect(viewModel.trendWeightExplanation.contains("onboarding"))

        for reason in AdjusterReason.allCases {
            let clause = TodayViewModel.adjustmentClause(for: reason)
            #expect(!clause.isEmpty)
            #expect(!clause.hasSuffix("."))
            #expect(!clause.contains("—"))
        }

        let raised = TodayViewModel.calorieExplanation(
            calories: 2300, adjustment: WeeklyAdjustment(offsetKcal: 100, reason: .progressingSlowly)
        )
        #expect(raised.contains("100 kcal added"))
        #expect(raised.contains("moving slower than planned"))
        #expect(raised.filter { $0 == "." }.count == 1)

        let lowered = TodayViewModel.calorieExplanation(
            calories: 2100, adjustment: WeeklyAdjustment(offsetKcal: -100, reason: .progressingQuickly)
        )
        #expect(lowered.contains("100 kcal taken off"))
        #expect(lowered.contains("faster than planned"))

        let same = TodayViewModel.calorieExplanation(
            calories: 2200, adjustment: WeeklyAdjustment(offsetKcal: 0, reason: .onTrack)
        )
        #expect(same.contains("stays the same"))
        #expect(same.contains("match the plan's estimate"))

        let safe = TodayViewModel.calorieExplanation(
            calories: 1500, adjustment: WeeklyAdjustment(offsetKcal: 90, reason: .atSafeLimit)
        )
        #expect(safe.contains("safe limit"))
        #expect(!safe.contains("added"))
    }

    // MARK: Day rollover and Health

    @Test func midnightRolloverRefreshesToday() async throws {
        let model = try makeModel(units: .metric)
        try await model.logWeight(kg: 80, date: start)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let clock = TestClock(start)
        let viewModel = TodayViewModel(
            model: model, now: { clock.now }, calendar: utc,
            sleep: { _ in
                guard clock.now == self.start else { throw CancellationError() }
                clock.now = self.start.addingTimeInterval(13 * 3_600)
            }
        )
        let midnight = try #require(TodayViewModel.nextMidnight(after: start, calendar: utc))
        #expect(midnight == start.addingTimeInterval(12 * 3_600))
        #expect(viewModel.hasWeighedInToday)
        #expect(viewModel.dayNumber == 1)

        await viewModel.watchForMidnight()
        #expect(viewModel.dayRevision == 1)
        #expect(viewModel.dayNumber == 2)
        #expect(!viewModel.hasWeighedInToday)
        #expect(viewModel.primaryAction == .weighIn)
    }

    @Test func deniedHealthDoesNotConnect() async throws {
        let model = try makeModel(units: .metric, health: FakeHealth(weightWriteAuthorized: false))
        let viewModel = TodayViewModel(model: model, now: { self.start })
        await viewModel.connectHealth()
        #expect(model.healthStatus == .notConnected)
        #expect(viewModel.healthAccessDenied)
        #expect(viewModel.healthErrorMessage?.contains("Open Settings") == true)
    }

    @Test func healthSyncWithNoReadsShowsTheSettingsHint() async throws {
        let health = FakeHealth()
        let model = try makeModel(units: .metric, health: health)
        try await model.connectHealth()
        #expect(model.healthReadEmpty)

        await health.enqueue(HealthWeightChanges(
            added: [HealthWeight(uuid: "a", date: self.start, kg: 80, isFromThisApp: false)],
            deletedUUIDs: []
        ))
        await model.syncWeights()
        #expect(!model.healthReadEmpty)
    }
}

/// A mutable clock for the midnight rollover test.
private final class TestClock {
    var now: Date
    init(_ now: Date) { self.now = now }
}
