// Tests/WorkoutViewModelTests.swift — workout logger: sets save and advance, relaunch keeps them, rest timer and units.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct WorkoutViewModelTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        calendar = utc
    }

    private func makeModel(
        units: UnitSystem = .metric,
        days: Int = 2,
        experience: Experience = .beginner,
        equipment: Equipment = .fullGym
    ) throws -> AppModel {
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
        let profile = UserProfile(
            sex: .male,
            birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180,
            startWeightKg: 80,
            experience: experience,
            targetWeightKg: 86,
            trainingDaysPerWeek: days,
            equipment: equipment,
            unitSystem: units,
            startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        return model
    }

    private func relaunch() throws -> AppModel {
        try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
    }

    private func exercise(loadType: LoadType) -> Exercise {
        Exercise(
            id: "test-exercise",
            name: "Test exercise",
            pattern: .squat,
            primary: .quads,
            loadType: loadType,
            equipment: [.fullGym],
            isCompound: true,
            cue: "Keep it steady."
        )
    }

    // MARK: Logging sets

    @Test func loggingASetMovesToTheNextSetAndSaves() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)
        let target = try #require(viewModel.currentTarget)

        #expect(viewModel.setNumber == 1)
        #expect(viewModel.repsInput == String(target.reps))
        if viewModel.showsLoad {
            #expect(!viewModel.loadInput.isEmpty)
            viewModel.loadInput = "20"
        } else {
            #expect(viewModel.loadInput.isEmpty)
        }
        viewModel.repsInput = "8"

        #expect(viewModel.logSet())
        let log = try #require(model.activeWorkout?.log(for: planned.exerciseID))
        #expect(log.sets.count == 1)
        #expect(log.sets[0].reps == 8)
        if viewModel.showsLoad {
            #expect(log.sets[0].loadKg == 20)
        } else {
            #expect(log.sets[0].loadKg == nil)
        }
        #expect(viewModel.setNumber == 2)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.restTimer.remaining(at: start) == planned.prescription.restSeconds)
    }

    @Test func invalidInputShowsAnErrorAndSavesNothing() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)

        viewModel.repsInput = ""
        if viewModel.showsLoad { viewModel.loadInput = "abc" }
        #expect(viewModel.logSet() == false)
        #expect(viewModel.errorMessage != nil)
        #expect(model.activeWorkout?.log(for: planned.exerciseID) == nil)
    }

    @Test func lastSetAsksOnceForRIRThenMovesToTheNextExercise() throws {
        let model = try makeModel(days: 2)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)
        let sets = planned.prescription.sets

        for index in 0..<sets {
            viewModel.repsInput = "8"
            if viewModel.showsLoad { viewModel.loadInput = "20" }
            #expect(viewModel.logSet())
            #expect(viewModel.isAskingRIR == (index == sets - 1))
        }
        #expect(viewModel.pendingRIRExerciseID == planned.exerciseID)

        viewModel.answerRIR(2)
        #expect(model.activeWorkout?.log(for: planned.exerciseID)?.rir == 2)
        #expect(viewModel.pendingRIRExerciseID == nil)
        #expect(viewModel.exerciseIndex == 1)
        #expect(viewModel.currentPlanned?.exerciseID != planned.exerciseID)
    }

    @Test func skippingTheRIRQuestionSavesNil() throws {
        let model = try makeModel(days: 2)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)

        for _ in 0..<planned.prescription.sets {
            viewModel.repsInput = "8"
            if viewModel.showsLoad { viewModel.loadInput = "20" }
            #expect(viewModel.logSet())
        }
        viewModel.answerRIR(nil)
        let log = try #require(model.activeWorkout?.log(for: planned.exerciseID))
        #expect(log.rir == nil)
        #expect(viewModel.pendingRIRExerciseID == nil)
    }

    @Test func bodyweightExerciseLogsWithoutALoad() throws {
        let model = try makeModel(days: 1, equipment: .bodyweight)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)

        #expect(viewModel.showsLoad == false)
        #expect(viewModel.loadInput.isEmpty)
        viewModel.repsInput = "10"
        #expect(viewModel.logSet())
        let log = try #require(model.activeWorkout?.log(for: planned.exerciseID))
        #expect(log.sets[0].loadKg == nil)
        #expect(log.sets[0].reps == 10)
    }

    @Test func timedExerciseMovesOnWithoutTheRIRQuestion() throws {
        let model = try makeModel(days: 1)
        try model.startWorkout(now: start)
        let timed = try #require(AppModel.catalog.first {
            $0.isTimed && $0.minExperience == .beginner && $0.equipment.contains(.fullGym)
        })
        let first = try #require(model.activeWorkout?.planned.first)
        if first.exerciseID != timed.id { try model.swapToday(first.exerciseID, with: timed.id) }
        for planned in model.activeWorkout?.planned ?? [] where planned.exerciseID != timed.id {
            try model.skipToday(planned.exerciseID)
        }
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        for _ in 0..<viewModel.totalSets { #expect(viewModel.logSet()) }
        #expect(!viewModel.isAskingRIR)
        #expect(viewModel.isWorkoutComplete)
    }

    @Test func deloadWeekAsksForOneSetFewer() throws {
        let model = try makeModel(experience: .experienced)
        // Five training weeks, twice a week.
        for week in 0..<5 {
            for offset in [week * 7, week * 7 + 3] {
                let date = start.addingTimeInterval(Double(offset) * 86_400)
                try model.startWorkout(now: date)
                for planned in model.activeWorkout?.planned ?? [] {
                    try model.logSet(LoggedSet(loadKg: 40, reps: 8), exerciseID: planned.exerciseID, now: date)
                }
                try model.finishWorkout(now: date)
            }
        }
        let deloadDay = start.addingTimeInterval(35 * 86_400)
        try model.startWorkout(now: deloadDay)
        #expect(model.activeWorkout?.isDeload == true)
        let viewModel = WorkoutViewModel(model: model, now: { deloadDay })
        let planned = try #require(viewModel.currentPlanned)
        #expect(viewModel.totalSets == planned.prescription.sets - 1)
        for _ in 0..<viewModel.totalSets { #expect(viewModel.logSet()) }
        #expect(viewModel.isAskingRIR)
        viewModel.answerRIR(2)
        #expect(viewModel.exerciseIndex == 1)
    }

    @Test func changedLoadStaysForTheNextSet() throws {
        let model = try makeModel(units: .imperial, experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        viewModel.loadInput = "132.5"
        #expect(viewModel.logSet())
        #expect(viewModel.loadInput == "132.5")
        #expect(viewModel.targetSummaryText.hasPrefix("132.5 lb"))
    }

    @Test func skippingAnExerciseMovesToTheNextOne() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = viewModel.planned
        #expect(viewModel.skipToday())
        #expect(viewModel.currentPlanned == planned[1])
        #expect(viewModel.planned.count == planned.count - 1)
        // Skipping the last one lands on an exercise that still exists.
        for _ in 2..<planned.count { #expect(viewModel.skipToday()) }
        #expect(viewModel.currentPlanned == planned.last)
    }

    // MARK: Leaving and coming back

    @Test func leavingAndComingBackKeepsEverySet() throws {
        let model = try makeModel(experience: .experienced)
        try model.startWorkout(now: start)
        let first = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(first.currentPlanned)
        let sets = planned.prescription.sets
        #expect(sets >= 3)

        var expected: [LoggedSet] = []
        for _ in 0..<2 {
            first.repsInput = "7"
            if first.showsLoad { first.loadInput = "30" }
            #expect(first.logSet())
            expected.append(LoggedSet(loadKg: first.showsLoad ? 30 : nil, reps: 7))
        }

        // A new screen and a relaunched database both pick up exactly where the user left off.
        let reopened = WorkoutViewModel(model: model, now: { self.start })
        #expect(reopened.currentPlanned?.exerciseID == planned.exerciseID)
        #expect(reopened.loggedSets == expected)
        #expect(reopened.setNumber == 3)

        let relaunched = try relaunch()
        let fromDisk = WorkoutViewModel(model: relaunched, now: { self.start })
        #expect(fromDisk.currentPlanned?.exerciseID == planned.exerciseID)
        #expect(fromDisk.loggedSets == expected)
        #expect(fromDisk.setNumber == 3)
    }

    // MARK: Rest timer

    @Test func restTimerStaysRightAfterA60SecondJumpOfTheClock() {
        var clock = start
        let timer = RestTimer(now: { clock })
        timer.start(seconds: 120)
        #expect(timer.remaining(at: clock) == 120)
        #expect(RestTimer.timeText(seconds: 120) == "2:00")

        clock = clock.addingTimeInterval(60)
        #expect(timer.remaining(at: clock) == 60)
        #expect(RestTimer.timeText(seconds: timer.remaining(at: clock)) == "1:00")

        timer.extend(by: 30)
        #expect(timer.remaining(at: clock) == 90)

        clock = clock.addingTimeInterval(90)
        #expect(timer.remaining(at: clock) == 0)

        timer.skip()
        #expect(timer.isSet == false)
    }

    // MARK: Units

    @Test func poundsInputIsSavedInKilograms() throws {
        let model = try makeModel(units: .imperial, experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)
        let target = try #require(viewModel.currentTarget)

        #expect(viewModel.units == .imperial)
        #expect(viewModel.showsLoad)
        let exercise = try #require(viewModel.currentExercise)
        #expect(viewModel.loadInput == WorkoutViewModel.loadInputText(
            kg: try #require(target.loadKg),
            exercise: exercise,
            units: .imperial
        ))

        viewModel.loadInput = "135"
        viewModel.repsInput = "8"
        #expect(viewModel.logSet())
        let saved = try #require(model.activeWorkout?.log(for: planned.exerciseID)?.sets.last?.loadKg)
        #expect(abs(saved - UnitConverter.lbToKg(135)) < 0.001)
    }

    @Test func poundsTargetsRoundToNearestFiveForBarbellAndDumbbell() {
        #expect(WorkoutViewModel.loadInputText(kg: 40, exercise: exercise(loadType: .barbell), units: .imperial) == "90")
        #expect(WorkoutViewModel.loadInputText(kg: 10, exercise: exercise(loadType: .dumbbell), units: .imperial) == "20")
        #expect(WorkoutViewModel.loadInputText(kg: 40, exercise: exercise(loadType: .machine), units: .imperial) == "88.2")
        #expect(WorkoutViewModel.loadInputText(kg: 40, exercise: exercise(loadType: .barbell), units: .metric) == "40")
    }

    // MARK: Swaps and finishing

    @Test func thisHurtsSwapsForTodayOnly() throws {
        let model = try makeModel(days: 1)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let original = try #require(viewModel.currentPlanned?.exerciseID)
        let choice = try #require(model.trainingAlternatives(to: original).first)

        #expect(viewModel.swapToday(with: choice.id))
        #expect(viewModel.currentPlanned?.exerciseID == choice.id)
        #expect(model.activeWorkout?.planned.first?.exerciseID == choice.id)
        #expect(model.program(on: start)?.days.first?.exercises.first?.exerciseID == original)
        #expect(model.swaps.isEmpty)
    }

    @Test func finishingReturnsSetsTimeAndEndsTheWorkout() throws {
        var clock = start
        let model = try makeModel(experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { clock })
        let kind = try #require(model.activeWorkout?.kind)

        viewModel.repsInput = "8"
        if viewModel.showsLoad { viewModel.loadInput = "60" }
        #expect(viewModel.logSet())
        #expect(viewModel.logSet())
        clock = clock.addingTimeInterval(1_800)

        let summary = try #require(viewModel.finish())
        #expect(summary.kind == kind)
        #expect(summary.setsDone == 2)
        #expect(summary.exercisesDone == 1)
        #expect(summary.duration == 1_800)
        #expect(summary.records.isEmpty)
        #expect(viewModel.summary == summary)
        #expect(model.activeWorkout == nil)
        #expect(model.workouts.count == 1)
    }

    @Test func finishingWithNoSetDiscardsTheWorkout() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })

        #expect(viewModel.finish() == nil)
        #expect(viewModel.summary == nil)
        #expect(model.activeWorkout == nil)
        #expect(model.workouts.isEmpty)
    }
}
