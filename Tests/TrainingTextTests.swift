// Tests/TrainingTextTests.swift — training titles, target formatting in both units, and Today's Start workout states.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

struct TrainingTextTests {
    private func exercise(loadType: LoadType = .barbell, isTimed: Bool = false) -> Exercise {
        Exercise(
            id: "test-exercise",
            name: "Test exercise",
            pattern: .squat,
            primary: .quads,
            loadType: loadType,
            equipment: [.fullGym],
            isCompound: true,
            isTimed: isTimed,
            cue: "Keep it steady."
        )
    }

    private func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    // MARK: Titles

    @Test func splitsAndDaysAndMusclesHaveTitles() {
        #expect(Split.fullBody.title == "Full Body")
        #expect(Split.upperLower.title == "Upper / Lower")
        #expect(Split.pushPullLegs.title == "Push / Pull / Legs")
        #expect(DayKind.fullBodyA.title == "Full Body A")
        #expect(DayKind.upperB.title == "Upper B")
        #expect(DayKind.legs.title == "Legs")
        #expect(MuscleGroup.quads.title == "Quads")
        #expect(MuscleGroup.shoulders.title == "Shoulders")

        let splitTitles = Set(Split.allCases.map(\.title))
        #expect(splitTitles.count == Split.allCases.count)
        let dayTitles = Set(DayKind.allCases.map(\.title))
        #expect(dayTitles.count == DayKind.allCases.count)
        let muscleTitles = Set(MuscleGroup.allCases.map(\.title))
        #expect(muscleTitles.count == MuscleGroup.allCases.count)
        #expect(LoadType.barbell.title == "Barbell")
    }

    @Test func workoutPositionCountsFromOne() {
        #expect(TrainingText.workoutPosition(index: 0, count: 4) == "Workout 1 of 4")
        #expect(TrainingText.workoutPosition(index: 1, count: 4) == "Workout 2 of 4")
        #expect(TrainingText.workoutPosition(index: 3, count: 4) == "Workout 4 of 4")
        #expect(TrainingText.workoutPosition(index: 0, count: 0) == "")
    }

    // MARK: Prescriptions and loads

    @Test func targetLineShowsSetsRepsAndMetricLoad() {
        let squat = exercise()
        let target = SetTarget(loadKg: 40, reps: 8, sets: 3)
        let prescription = Prescription(sets: 3, minReps: 6, maxReps: 10, targetRIR: 2, restSeconds: 120)
        let line = TrainingText.targetLine(
            target: target, prescription: prescription, exercise: squat, units: .metric
        )
        #expect(line == "3 × 8 reps · 40 kg")

        let bodyweight = exercise(loadType: .bodyweight)
        let bodyLine = TrainingText.targetLine(
            target: SetTarget(loadKg: nil, reps: 10, sets: 2), prescription: prescription, exercise: bodyweight, units: .metric
        )
        #expect(bodyLine == "2 × 10 reps · Bodyweight")

        let band = exercise(loadType: .band)
        let bandLine = TrainingText.targetLine(
            target: SetTarget(loadKg: nil, reps: 12, sets: 3), prescription: prescription, exercise: band, units: .metric
        )
        #expect(bandLine == "3 × 12 reps · Band")

        let plank = exercise(loadType: .bodyweight, isTimed: true)
        let timedPrescription = Prescription(sets: 3, minReps: 20, maxReps: 60, targetRIR: nil, restSeconds: 60)
        let timedLine = TrainingText.targetLine(
            target: SetTarget(loadKg: nil, reps: 30, sets: 3),
            prescription: timedPrescription,
            exercise: plank,
            units: .metric
        )
        #expect(timedLine == "3 × 30 s · Bodyweight")
    }

    @Test func targetLineRoundsBarbellAndDumbbellPoundsToNearestFive() {
        let prescription = Prescription(sets: 3, minReps: 6, maxReps: 10, targetRIR: 2, restSeconds: 120)
        let barbell = exercise(loadType: .barbell)
        // 40 kg is 88.2 lb, which rounds to 90 lb.
        let barbellLine = TrainingText.targetLine(
            target: SetTarget(loadKg: 40, reps: 8, sets: 3),
            prescription: prescription,
            exercise: barbell,
            units: .imperial
        )
        #expect(barbellLine == "3 × 8 reps · \(number(90)) lb")

        let dumbbell = exercise(loadType: .dumbbell)
        // 10 kg is 22.0 lb, which rounds to 20 lb.
        let dumbbellLine = TrainingText.targetLine(
            target: SetTarget(loadKg: 10, reps: 10, sets: 3),
            prescription: prescription,
            exercise: dumbbell,
            units: .imperial
        )
        #expect(dumbbellLine == "3 × 10 reps · \(number(20)) lb")

        // Machines keep the exact conversion to one decimal.
        let machine = exercise(loadType: .machine)
        let machineLine = TrainingText.targetLine(
            target: SetTarget(loadKg: 40, reps: 10, sets: 3),
            prescription: prescription,
            exercise: machine,
            units: .imperial
        )
        #expect(machineLine == "3 × 10 reps · \(number(88.2)) lb")
    }

    @Test func prescriptionTextFallsBackToTheRepRange() {
        let squat = exercise()
        let prescription = Prescription(sets: 3, minReps: 6, maxReps: 10, targetRIR: 2, restSeconds: 120)
        #expect(TrainingText.prescriptionText(prescription, exercise: squat) == "3 × 6-10 reps")

        let single = Prescription(sets: 2, minReps: 8, maxReps: 8, targetRIR: 2, restSeconds: 90)
        #expect(TrainingText.prescriptionText(single, exercise: squat) == "2 × 8 reps")

        let plank = exercise(loadType: .bodyweight, isTimed: true)
        let timed = Prescription(sets: 3, minReps: 20, maxReps: 60, targetRIR: nil, restSeconds: 60)
        #expect(TrainingText.prescriptionText(timed, exercise: plank) == "3 × 20-60 s")

        let line = TrainingText.targetLine(
            target: nil, prescription: prescription, exercise: squat, units: .metric
        )
        #expect(line == "3 × 6-10 reps")
    }

    // MARK: Return after a gap

    @Test func returnNoteStartsAtSevenDaysWithoutAWorkout() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let start = Date(timeIntervalSince1970: 1_767_268_800)
        func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

        #expect(TrainingText.isReturningAfterGap(lastFinished: nil, today: day(30), calendar: utc) == false)
        #expect(TrainingText.isReturningAfterGap(lastFinished: day(0), today: day(6), calendar: utc) == false)
        #expect(TrainingText.isReturningAfterGap(lastFinished: day(0), today: day(7), calendar: utc))
        #expect(TrainingText.isReturningAfterGap(lastFinished: day(0), today: day(30), calendar: utc))
    }
}

@MainActor
struct TodayWorkoutActionTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func day(_ offset: Int) -> Date {
        start.addingTimeInterval(Double(offset) * 86_400)
    }

    private func makeModel(goal: Goal = .buildMuscle, targetWeightKg: Double? = nil) throws -> AppModel {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: FakeHealth(),
            defaults: defaults,
            calendar: utc
        )
        let profile = UserProfile(
            sex: .male,
            birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180,
            startWeightKg: 80,
            goal: goal,
            targetWeightKg: targetWeightKg,
            startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        return model
    }

    @Test func startWorkoutIsPrimaryBetweenWeighInAndFinishedWorkout() async throws {
        let model = try makeModel()
        let viewModel = TodayViewModel(model: model, now: { self.start }, calendar: utc)

        #expect(viewModel.hasWeighedInToday == false)
        #expect(viewModel.showsStartWorkout == false)

        try await model.logWeight(kg: 80, date: start)
        #expect(viewModel.hasWeighedInToday)
        #expect(viewModel.hasFinishedWorkoutToday == false)
        #expect(viewModel.showsStartWorkout)

        try model.startWorkout(now: start)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 20, reps: 8), exerciseID: first.exerciseID, now: start)
        try model.finishWorkout(now: start.addingTimeInterval(1_800))

        #expect(viewModel.hasFinishedWorkoutToday)
        #expect(viewModel.showsStartWorkout == false)
    }

    @Test func goalReachedCardTakesThePrimarySlot() async throws {
        let model = try makeModel(goal: .loseFat, targetWeightKg: 76)
        for offset in 0..<3 {
            try await model.logWeight(kg: 75.8, date: day(offset))
        }
        let viewModel = TodayViewModel(model: model, now: { self.day(2) }, calendar: utc)

        #expect(viewModel.hasWeighedInToday)
        #expect(viewModel.goalReached != nil)
        #expect(viewModel.showsStartWorkout == false)
    }

    @Test func finishedWorkoutOnAnotherDayDoesNotHideStartWorkout() async throws {
        let model = try makeModel()
        let viewModel = TodayViewModel(model: model, now: { self.day(1) }, calendar: utc)

        try model.startWorkout(now: start)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 20, reps: 8), exerciseID: first.exerciseID, now: start)
        try model.finishWorkout(now: start.addingTimeInterval(1_800))
        try await model.logWeight(kg: 80, date: day(1))

        #expect(viewModel.hasFinishedWorkoutToday == false)
        #expect(viewModel.showsStartWorkout)
    }
}
