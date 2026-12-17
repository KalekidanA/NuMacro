// Tests/TrainingModelTests.swift — saving workouts and swaps, and the program the app shows.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct TrainingModelTests {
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

    private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

    private func profile(days: Int = 3, experience: Experience = .beginner) -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, experience: experience, trainingDaysPerWeek: days, startDate: start
        )
    }

    private func relaunch() throws -> AppModel {
        try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
    }

    private func makeModel(_ profile: UserProfile? = nil) throws -> AppModel {
        let model = try relaunch()
        try model.completeOnboarding(profile ?? self.profile(), termsVersion: "1.0", now: start)
        return model
    }

    /// Does the first exercise of the next workout, every set at `reps`.
    @discardableResult
    private func train(_ model: AppModel, on date: Date, loadKg: Double = 60, reps: Int = 8) throws -> [PersonalRecord] {
        try model.startWorkout(now: date)
        let first = try #require(model.activeWorkout?.planned.first)
        for _ in 0..<first.prescription.sets {
            try model.logSet(LoggedSet(loadKg: loadKg, reps: reps), exerciseID: first.exerciseID, now: date)
        }
        return try model.finishWorkout(now: date.addingTimeInterval(3_600))
    }

    private func contains(_ id: String, _ model: AppModel) -> Bool {
        model.program(on: start)?.days.contains { $0.exercises.contains { $0.exerciseID == id } } ?? false
    }

    // MARK: Workouts

    @Test func unfinishedWorkoutSurvivesRelaunch() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 40, reps: 8), exerciseID: first.exerciseID, now: start)
        try model.logSet(LoggedSet(loadKg: 40, reps: 7), exerciseID: first.exerciseID, now: start)
        try model.setRIR(2, exerciseID: first.exerciseID)

        let reopened = try relaunch()
        #expect(reopened.activeWorkout == model.activeWorkout)
        let log = try #require(reopened.activeWorkout?.log(for: first.exerciseID))
        #expect(log.sets == [LoggedSet(loadKg: 40, reps: 8), LoggedSet(loadKg: 40, reps: 7)])
        #expect(log.rir == 2)
        #expect(log.minReps == first.prescription.minReps)

        // Starting again keeps the running workout.
        try reopened.startWorkout(now: day(1))
        #expect(reopened.activeWorkout == model.activeWorkout)
    }

    @Test func finishingMovesOnByOneDayAndWrapsAround() throws {
        let model = try makeModel()
        var seen: [Int] = []
        for offset in 0..<4 {
            seen.append(try #require(model.nextWorkoutDay(on: day(offset))).index)
            try train(model, on: day(offset))
        }
        #expect(seen == [0, 1, 2, 0])
        #expect(model.workouts.count == 4)
        #expect(model.activeWorkout == nil)
        #expect(try relaunch().nextWorkoutDay(on: day(4))?.index == 1)
    }

    @Test func fewerTrainingDaysStillGiveANextWorkout() throws {
        let model = try makeModel(profile(days: 6))
        for offset in 0..<4 { try train(model, on: day(offset)) }
        #expect(model.nextWorkoutDay(on: day(4))?.index == 4)
        var edited = try #require(model.profile)
        edited.trainingDaysPerWeek = 3
        try model.updateProfile(edited, now: day(4))
        #expect(model.nextWorkoutDay(on: day(4))?.index == 1)
    }

    @Test func discardingDeletesTheWorkout() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        try model.discardWorkout()
        #expect(model.activeWorkout == nil)
        #expect(try relaunch().activeWorkout == nil)
        #expect(model.nextWorkoutDay(on: start)?.index == 0)
    }

    @Test func finishingWithoutASetDoesNotCount() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        #expect(try model.finishWorkout(now: start).isEmpty)
        #expect(model.workouts.isEmpty)
        #expect(model.activeWorkout == nil)
        #expect(model.nextWorkoutDay(on: start)?.index == 0)
    }

    @Test func targetsAndRecordsFollowLoggedSets() throws {
        let model = try makeModel(profile(days: 1))
        #expect(try train(model, on: day(0), loadKg: 60, reps: 8).isEmpty)
        let planned = try #require(model.nextWorkoutDay(on: day(2))?.exercises.first)
        let target = try #require(model.setTarget(for: planned, on: day(2)))
        #expect(target.reps == 9)
        #expect(try #require(target.loadKg) > 55)

        // Sets of the running workout don't move its own targets.
        try model.startWorkout(now: day(2))
        try model.logSet(LoggedSet(loadKg: 60, reps: 12), exerciseID: planned.exerciseID, now: day(2))
        #expect(model.setTarget(for: planned, on: day(2)) == target)

        let records = try model.finishWorkout(now: day(2))
        #expect(records.map(\.exerciseID) == [planned.exerciseID])
        #expect(records.first?.kind == .estimatedMax)
    }

    // MARK: Program over time

    @Test func beginnersEaseInForFourteenDaysOfTraining() throws {
        let model = try makeModel()
        func sets(_ date: Date) -> Int? { model.program(on: date)?.days.first?.exercises.first?.prescription.sets }
        // Nothing done yet: still the first days, however long ago onboarding was.
        #expect(sets(day(30)) == 2)
        try train(model, on: day(30))
        #expect(sets(day(43)) == 2)
        #expect(sets(day(44)) == 3)

        let experienced = try makeModel(profile(experience: .experienced))
        #expect(experienced.program(on: start)?.days.first?.exercises.first?.prescription.sets == 3)
    }

    @Test func goalChangeKeepsWorkoutsSwapsAndDeload() throws {
        let model = try makeModel()
        // Five training weeks, twice a week.
        for week in 0..<5 {
            try train(model, on: day(week * 7))
            try train(model, on: day(week * 7 + 3))
        }
        let original = try #require(model.program(on: start)?.days.first?.exercises.first?.exerciseID)
        let choice = try #require(model.trainingAlternatives(to: original).first)
        try model.swapExercise(original, with: choice.id)
        #expect(model.isDeloadWeek(on: day(35)))

        var edited = try #require(model.profile)
        edited.goal = .maintain
        try model.updateProfile(edited, now: day(34))
        #expect(model.workouts.count == 10)
        #expect(model.swaps == [original: choice.id])
        #expect(model.isDeloadWeek(on: day(35)))

        try model.startWorkout(now: day(35))
        #expect(model.activeWorkout?.isDeload == true)
    }

    // MARK: Swaps

    @Test func swapSurvivesRelaunchAndCanBeUndone() throws {
        let model = try makeModel(profile(days: 1))
        let before = model.program(on: start)
        let original = try #require(before?.days.first?.exercises.first?.exerciseID)
        let choices = model.trainingAlternatives(to: original)
        let second = try #require(choices.dropFirst().first)
        try model.swapExercise(original, with: choices[0].id)
        #expect(contains(choices[0].id, try relaunch()))
        #expect(!contains(original, try relaunch()))

        // Swapping the replacement again moves the same swap.
        try model.swapExercise(choices[0].id, with: second.id)
        #expect(model.swaps == [original: second.id])
        #expect(contains(second.id, model))

        try model.swapExercise(second.id, with: original)
        #expect(model.swaps.isEmpty)
        #expect(try relaunch().program(on: start) == before)
    }

    @Test func swappingAnyExerciseForAnyChoiceRemovesItEverywhere() throws {
        for days in 1...6 {
            let model = try makeModel(profile(days: days))
            for planned in model.program(on: start)?.days.flatMap(\.exercises) ?? [] {
                let id = planned.exerciseID
                for choice in model.trainingAlternatives(to: id) {
                    try model.swapExercise(id, with: choice.id)
                    #expect(contains(choice.id, model), "\(days) days: \(id) to \(choice.id)")
                    #expect(!contains(id, model), "\(days) days: \(id) to \(choice.id)")
                    try model.deleteSwaps()
                }
            }
        }
    }

    @Test func alternativesLeaveOutTheSameDay() throws {
        let model = try makeModel(profile(days: 6, experience: .experienced))
        for day in model.program()?.days ?? [] {
            let ids = Set(day.exercises.map(\.exerciseID))
            for id in ids {
                #expect(ids.isDisjoint(with: model.trainingAlternatives(to: id).map(\.id)))
            }
        }
    }

    @Test func unsafeSwapIsIgnored() throws {
        var hurt = profile(days: 1)
        hurt.injuries = [.knee]
        let model = try makeModel(hurt)
        let original = try #require(model.program(on: start)?.days.first?.exercises.first?.exerciseID)
        let unsafe = try #require(AppModel.catalog.first { $0.avoidFor.contains(.knee) })
        try model.swapExercise(original, with: unsafe.id)
        #expect(model.swaps.isEmpty)
        try model.startWorkout(now: start)
        try model.swapToday(original, with: unsafe.id)
        #expect(model.activeWorkout?.planned.first?.exerciseID == original)
    }

    @Test func swapTodayChangesOnlyTheRunningWorkoutAndKeepsSets() throws {
        let model = try makeModel(profile(days: 1))
        let before = model.program(on: start)
        try model.startWorkout(now: start)
        let original = try #require(model.activeWorkout?.planned.first?.exerciseID)
        let choice = try #require(model.trainingAlternatives(to: original).first)
        try model.logSet(LoggedSet(loadKg: 40, reps: 8), exerciseID: original, now: start)
        try model.swapToday(original, with: choice.id)
        #expect(model.activeWorkout?.planned.first?.exerciseID == choice.id)
        #expect(model.activeWorkout?.planned.first?.prescription.sets == 2)
        #expect(model.activeWorkout?.log(for: original)?.sets.count == 1)
        #expect(model.program(on: start) == before)
        #expect(model.swaps.isEmpty)
    }

    @Test func skipTodayLeavesTheProgramAlone() throws {
        let model = try makeModel()
        let before = model.program(on: start)
        try model.startWorkout(now: start)
        let planned = try #require(model.activeWorkout?.planned)
        try model.logSet(LoggedSet(loadKg: 40, reps: 8), exerciseID: planned[0].exerciseID, now: start)
        try model.skipToday(planned[0].exerciseID)
        #expect(model.activeWorkout?.planned == Array(planned.dropFirst()))
        #expect(model.activeWorkout?.log(for: planned[0].exerciseID)?.sets.count == 1)
        #expect(model.program(on: start) == before)
    }

    // MARK: Apple Health

    private func makeConnectedModel(_ health: FakeHealth) async throws -> AppModel {
        let model = try AppModel(container: container, health: health, defaults: defaults, calendar: calendar)
        try model.completeOnboarding(profile(), termsVersion: "1.0", now: start)
        try await model.connectHealth()
        return model
    }

    @Test func finishedWorkoutIsSavedToHealthOnce() async throws {
        let health = FakeHealth()
        let model = try await makeConnectedModel(health)
        // The last set is at the start and the workout is finished an hour later.
        try train(model, on: start)
        await model.saveWorkoutsToHealth()
        await model.saveWorkoutsToHealth()
        let workout = try #require(model.workouts.first)
        #expect(await health.savedWorkouts == [
            HealthWorkout(id: workout.id, start: start, end: start.addingTimeInterval(600))
        ])
        #expect(try context(model).map(\.healthKitUUID) == ["workout-1"])
    }

    @Test func failedHealthSaveIsTriedAgainAfterTheNextWorkout() async throws {
        let health = FakeHealth()
        let model = try await makeConnectedModel(health)
        await health.failNextWorkoutSave()
        try train(model, on: day(0))
        await model.saveWorkoutsToHealth()
        #expect(await health.savedWorkouts.isEmpty)
        #expect(model.workouts.count == 1)
        try train(model, on: day(1))
        await model.saveWorkoutsToHealth()
        #expect(await health.savedWorkouts.map(\.start) == [day(0), day(1)])
    }

    @Test func healthIsLeftAloneWithoutPermissionOrConnection() async throws {
        let denied = FakeHealth(allowsWriting: false)
        let model = try await makeConnectedModel(denied)
        await model.saveWorkoutsToHealth()
        #expect(await denied.workoutPermissionChecks == 0) // never asks before a workout is finished
        try train(model, on: start)
        await model.saveWorkoutsToHealth()
        #expect(await denied.workoutPermissionChecks == 1)
        #expect(await denied.savedWorkouts.isEmpty)

        try await model.deleteAllData()
        try model.completeOnboarding(profile(), termsVersion: "1.0", now: start)
        try train(model, on: start)
        await model.saveWorkoutsToHealth()
        #expect(await denied.workoutPermissionChecks == 1)
    }

    @Test func workoutContinuedTheNextDayIsNotSavedToHealth() async throws {
        let health = FakeHealth()
        let model = try await makeConnectedModel(health)
        try model.startWorkout(now: start)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 40, reps: 8), exerciseID: first.exerciseID, now: day(1))
        try model.finishWorkout(now: day(1))
        await model.saveWorkoutsToHealth()
        #expect(await health.savedWorkouts.isEmpty)
    }

    private func context(_ model: AppModel) throws -> [WorkoutRecord] {
        try model.context.fetch(FetchDescriptor<WorkoutRecord>())
    }

    // MARK: Progress

    @Test func adherenceAndStrengthLinesFollowFinishedWorkouts() throws {
        let model = try makeModel()
        #expect(model.trainingAdherence(on: day(20)) == nil)
        #expect(model.strengthLifts(on: day(20)).isEmpty)
        for offset in [0, 3, 7] { try train(model, on: day(offset), loadKg: 60, reps: 10) }
        // 3 of 6 planned workouts in two weeks.
        #expect(model.trainingAdherence(on: day(14)) == 0.5)
        let lift = try #require(model.strengthLifts(on: day(14)).first)
        #expect(lift.points[0].yourPaceKg == 80)
        // Beginner full plan: 1.5% of 80 kg a week. Half of the workouts done gives half of it.
        #expect(abs(lift.points[10].fullPlanKg - 92) < 0.001)
        #expect(abs(lift.points[10].yourPaceKg - 86) < 0.001)
    }

    // MARK: Storage

    @Test func deleteAllDataClearsTraining() async throws {
        let model = try makeModel()
        try train(model, on: start)
        let original = try #require(model.program(on: start)?.days.first?.exercises.first?.exerciseID)
        try model.swapExercise(original, with: try #require(model.trainingAlternatives(to: original).first).id)
        try model.startWorkout(now: day(1))
        try await model.deleteAllData()
        for current in [model, try relaunch()] {
            #expect(current.workouts.isEmpty)
            #expect(current.activeWorkout == nil)
            #expect(current.swaps.isEmpty)
            #expect(current.program() == nil)
        }
    }

    /// The database as it was before workouts existed (P08 to P18).
    @Test func databaseFromBeforeTrainingStillOpens() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "numacro-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "old.store")
        let saved = profile()
        do {
            let schema = Schema([ProfileRecord.self, WeightRecord.self, AdjustmentRecord.self])
            let old = try ModelContainer(
                for: schema,
                configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            )
            let context = ModelContext(old)
            context.insert(try ProfileRecord(saved, termsVersion: "1.0", now: start))
            context.insert(WeightRecord(WeightSample(date: start, kg: 81)))
            try context.save()
        }
        let schema = Schema(AppSchema.models)
        let upgraded = try ModelContainer(
            for: schema,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
        let model = try AppModel(container: upgraded, health: FakeHealth(), defaults: defaults, calendar: calendar)
        #expect(model.profile == saved)
        #expect(model.samples.map(\.kg) == [81])
        try train(model, on: start)
        #expect(model.workouts.count == 1)
    }
}

private extension AppModel {
    func deleteSwaps() throws {
        try commit { try context.delete(model: SwapRecord.self) }
    }
}
