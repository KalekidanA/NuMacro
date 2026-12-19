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
        equipment: Equipment = .fullGym,
        scheduler: (any ReminderScheduler)? = nil
    ) throws -> AppModel {
        let model = try AppModel(
            container: container,
            health: FakeHealth(),
            scheduler: scheduler ?? NotificationReminderScheduler(),
            defaults: defaults,
            calendar: calendar
        )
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

    // MARK: Tick to log, edit and delete

    @Test func tickingASetLogsOnceAndIgnoresASecondQuickTap() throws {
        var clock = start
        let model = try makeModel(experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { clock })

        #expect(viewModel.tickCurrentSet())
        #expect(viewModel.loggedSets.count == 1)
        // A second tap within the cooldown is ignored.
        #expect(viewModel.tickCurrentSet() == false)
        #expect(viewModel.loggedSets.count == 1)

        clock = clock.addingTimeInterval(1)
        #expect(viewModel.tickCurrentSet())
        #expect(viewModel.loggedSets.count == 2)
    }

    @Test func editingALoggedSetSavesNewValues() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)

        viewModel.repsInput = "8"
        if viewModel.showsLoad { viewModel.loadInput = "20" }
        #expect(viewModel.logSet())

        viewModel.beginEditingLoggedSet(at: 0)
        #expect(viewModel.editingSetIndex == 0)
        viewModel.editRepsInput = "10"
        if viewModel.showsLoad {
            viewModel.editLoadInput = "25"
            viewModel.adjustEditLoad(by: 1)
            #expect(viewModel.editLoadInput == WorkoutViewModel.text(for: 25 + max(viewModel.loadStep, 0.5)))
            viewModel.editLoadInput = "25"
        }
        #expect(viewModel.saveEditedSet())
        #expect(viewModel.editingSetIndex == nil)
        let saved = try #require(model.activeWorkout?.log(for: planned.exerciseID)?.sets.first)
        #expect(saved.reps == 10)
        if viewModel.showsLoad { #expect(saved.loadKg == 25) }

        // An empty reps field keeps the editor open with a plain message.
        viewModel.beginEditingLoggedSet(at: 0)
        viewModel.editRepsInput = ""
        #expect(viewModel.saveEditedSet() == false)
        #expect(viewModel.errorMessage != nil)
        #expect(viewModel.editingSetIndex == 0)
    }

    @Test func deletingALoggedSetOffersUndoAndRestoresItInPlace() throws {
        let model = try makeModel(days: 1, experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)

        viewModel.repsInput = "6"
        if viewModel.showsLoad { viewModel.loadInput = "30" }
        #expect(viewModel.logSet())
        viewModel.repsInput = "7"
        #expect(viewModel.logSet())

        viewModel.beginEditingLoggedSet(at: 0)
        #expect(viewModel.deleteEditingSet())
        #expect(viewModel.editingSetIndex == nil)
        #expect(viewModel.deletedSetUndo != nil)
        #expect(viewModel.loggedSets.map(\.reps) == [7])

        viewModel.undoDeleteSet()
        #expect(viewModel.deletedSetUndo == nil)
        #expect(viewModel.loggedSets.map(\.reps) == [6, 7])

        // Removing the last set drops the log entry; Undo brings it back.
        viewModel.beginEditingLoggedSet(at: 0)
        #expect(viewModel.deleteEditingSet())
        viewModel.beginEditingLoggedSet(at: 0)
        #expect(viewModel.deleteEditingSet())
        #expect(viewModel.loggedSets.isEmpty)
        #expect(model.activeWorkout?.log(for: planned.exerciseID) == nil)
        viewModel.undoDeleteSet()
        #expect(viewModel.loggedSets.map(\.reps) == [7])
    }

    // MARK: RIR prompt, restore and finish

    @Test func rirPromptDoesNotBlockTheNextExerciseAndSurvivesRelaunch() throws {
        var clock = start
        let model = try makeModel(days: 2, experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { clock })
        let first = try #require(viewModel.currentPlanned)
        let firstSets = viewModel.totalSets

        for _ in 0..<firstSets {
            viewModel.repsInput = "8"
            if viewModel.showsLoad { viewModel.loadInput = "40" }
            #expect(viewModel.logSet())
            clock = clock.addingTimeInterval(1)
        }
        #expect(viewModel.isAskingRIR)
        #expect(viewModel.pendingRIRExerciseID == first.exerciseID)
        #expect(viewModel.exerciseIndex == 1)
        #expect(model.pendingRIRExerciseID == first.exerciseID)

        // The next exercise can be logged while the prompt is still showing.
        let second = try #require(viewModel.currentPlanned)
        viewModel.repsInput = "10"
        if viewModel.showsLoad { viewModel.loadInput = "20" }
        #expect(viewModel.logSet())
        #expect(model.activeWorkout?.log(for: second.exerciseID)?.sets.count == 1)

        // A relaunched app brings back the prompt and the logged set.
        let relaunched = try relaunch()
        let reopened = WorkoutViewModel(model: relaunched, now: { clock })
        #expect(reopened.isAskingRIR)
        #expect(reopened.pendingRIRExerciseID == first.exerciseID)
        #expect(reopened.exerciseIndex == 1)
        #expect(reopened.loggedSets.map(\.reps) == [10])

        reopened.repsInput = "12"
        reopened.answerRIR(2)
        #expect(relaunched.activeWorkout?.log(for: first.exerciseID)?.rir == 2)
        #expect(!reopened.isAskingRIR)
        #expect(relaunched.pendingRIRExerciseID == nil)
        #expect(reopened.repsInput == "12")
    }

    @Test func restTimerIsSavedAndRestoredAfterRelaunch() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let planned = try #require(model.activeWorkout?.planned.first)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        viewModel.repsInput = "8"
        if viewModel.showsLoad { viewModel.loadInput = "20" }
        #expect(viewModel.logSet())

        let expectedEnd = start.addingTimeInterval(Double(planned.prescription.restSeconds))
        #expect(model.restEndsAt == expectedEnd)

        let relaunched = try relaunch()
        #expect(relaunched.restEndsAt == expectedEnd)
        let reopened = WorkoutViewModel(model: relaunched, now: { self.start })
        #expect(reopened.restTimer.remaining(at: start) == planned.prescription.restSeconds)
        #expect(reopened.loggedSets.count == 1)
    }

    @Test func restTimerNotificationIsSetAndCancelled() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)

        let end = start.addingTimeInterval(90)
        await model.setRestEnd(end, now: start)
        #expect(model.restEndsAt == end)
        let request = try #require(scheduler.scheduled.last)
        #expect(request.id == ReminderCatalog.restTimerID)
        #expect(request.trigger == .once(date: end))
        #expect(scheduler.pendingIDs.contains(ReminderCatalog.restTimerID))

        // Extending replaces the old notification with the new end time.
        let extendedEnd = end.addingTimeInterval(30)
        await model.setRestEnd(extendedEnd, now: start)
        #expect(scheduler.cancelledIDs.contains([ReminderCatalog.restTimerID]))
        #expect(try #require(scheduler.scheduled.last).trigger == .once(date: extendedEnd))

        // Skipping clears it.
        await model.setRestEnd(nil, now: start)
        #expect(model.restEndsAt == nil)
        #expect(!scheduler.pendingIDs.contains(ReminderCatalog.restTimerID))
        #expect(defaults.object(forKey: AppModel.Key.restEndsAt) == nil)

        // Without notification permission nothing is scheduled, but the end time is still saved.
        scheduler.permissionState = .denied
        await model.setRestEnd(end, now: start)
        #expect(model.restEndsAt == end)
        #expect(!scheduler.pendingIDs.contains(ReminderCatalog.restTimerID))
    }

    @Test func finishCheckAsksBeforeDiscardOrEarlyFinish() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        #expect(viewModel.finishCheck == .confirmDiscard)

        #expect(viewModel.discard())
        #expect(model.activeWorkout == nil)
        #expect(model.workouts.isEmpty)

        try model.startWorkout(now: start)
        let second = WorkoutViewModel(model: model, now: { self.start })
        second.repsInput = "8"
        if second.showsLoad { second.loadInput = "20" }
        #expect(second.logSet())
        #expect(second.finishCheck == .confirmEarly)
    }

    @Test func finishCheckIsReadyOnceEveryExerciseIsDone() throws {
        let model = try makeModel(days: 1, experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        var safety = 0
        while !viewModel.isWorkoutComplete && safety < 120 {
            viewModel.repsInput = "8"
            if viewModel.showsLoad { viewModel.loadInput = "20" }
            #expect(viewModel.logSet())
            safety += 1
        }
        #expect(viewModel.isWorkoutComplete)
        #expect(viewModel.finishCheck == .ready)
    }

    @Test func finishSummaryIncludesVolumeAndClearsTheRestTimer() throws {
        let model = try makeModel(experience: .experienced)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        viewModel.repsInput = "8"
        let hadLoad = viewModel.showsLoad
        if hadLoad { viewModel.loadInput = "60" }
        #expect(viewModel.logSet())
        let loggedLoad = model.activeWorkout?.logged.first?.sets.first?.loadKg

        let summary = try #require(viewModel.finish())
        let expectedVolume = hadLoad ? (loggedLoad ?? 0) * 8 : 0
        #expect(summary.volumeKg == expectedVolume)
        #expect(summary.setsDone == 1)
        #expect(model.activeWorkout == nil)
        #expect(model.restEndsAt == nil)

        // Volume adds load times reps and skips timed holds.
        let logged = [
            LoggedExercise(
                exerciseID: "lift", date: start, minReps: 8, maxReps: 12,
                sets: [LoggedSet(loadKg: 60, reps: 8), LoggedSet(loadKg: 60, reps: 10)]
            ),
            LoggedExercise(
                exerciseID: "plank", date: start, minReps: 20, maxReps: 60,
                sets: [LoggedSet(loadKg: nil, reps: 30)]
            )
        ]
        #expect(WorkoutViewModel.volumeKg(of: logged) { $0 == "plank" } == 1_080)
    }

    @Test func swappingTodayKeepsTheOldSetsInTheWorkout() throws {
        let model = try makeModel(days: 1)
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let original = try #require(viewModel.currentPlanned?.exerciseID)
        let choice = try #require(model.trainingAlternatives(to: original).first)

        viewModel.repsInput = "8"
        if viewModel.showsLoad { viewModel.loadInput = "40" }
        #expect(viewModel.logSet())
        let oldSet = try #require(model.activeWorkout?.log(for: original)?.sets.first)

        #expect(viewModel.swapToday(with: choice.id))
        #expect(viewModel.currentPlanned?.exerciseID == choice.id)
        #expect(model.activeWorkout?.log(for: original)?.sets == [oldSet])
        #expect(model.activeWorkout?.logged.contains { $0.exerciseID == original } == true)

        let newSets = viewModel.totalSets
        for _ in 0..<newSets {
            viewModel.repsInput = "8"
            if viewModel.showsLoad { viewModel.loadInput = "20" }
            #expect(viewModel.logSet())
        }
        #expect(model.activeWorkout?.log(for: choice.id)?.sets.count == newSets)
        let summary = try #require(viewModel.finish())
        #expect(summary.setsDone == 1 + newSets)
    }

    @Test func restTimerReportsEndChanges() {
        let clock = start
        var changes: [Date?] = []
        let timer = RestTimer(now: { clock }, onChange: { changes.append($0) })
        timer.start(seconds: 90)
        #expect(changes == [start.addingTimeInterval(90)])
        timer.extend(by: 30)
        #expect(changes.last == start.addingTimeInterval(120))
        timer.skip()
        #expect(changes.count == 3)
        #expect(changes[2] == nil)
    }
}
