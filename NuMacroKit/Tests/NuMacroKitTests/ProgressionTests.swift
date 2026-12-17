// NuMacroKit/Tests/NuMacroKitTests/ProgressionTests.swift — progression, deloads and personal records (plan 2.8).
import Foundation
import Testing
@testable import NuMacroKit

struct ProgressionTests {
    private let today = Date(timeIntervalSince1970: 1_768_435_200) // 2026-01-15 12:00 UTC

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = 2 // Monday
        return calendar
    }

    private func daysAgo(_ days: Int) -> Date {
        today.addingTimeInterval(-Double(days) * 86_400)
    }

    private let monday = Date(timeIntervalSince1970: 1_767_614_400) // 2026-01-05 12:00 UTC

    private func day(_ offset: Int) -> Date {
        monday.addingTimeInterval(Double(offset) * 86_400)
    }

    private func exercise(
        loadType: LoadType = .barbell,
        startLoadFactor: Double = 0.5,
        isTimed: Bool = false
    ) -> Exercise {
        Exercise(
            id: "test-exercise",
            name: "Test Exercise",
            pattern: .squat,
            primary: .quads,
            loadType: loadType,
            equipment: [.fullGym],
            isCompound: true,
            isTimed: isTimed,
            startLoadFactor: startLoadFactor,
            cue: "Brace and drive up."
        )
    }

    private let prescription = Prescription(sets: 3, minReps: 6, maxReps: 10, targetRIR: 2, restSeconds: 120)

    private func session(
        daysAgo daysBack: Int,
        reps: [Int],
        loadKg: Double? = 60,
        rir: Int? = 2,
        isDeload: Bool = false
    ) -> LoggedExercise {
        LoggedExercise(
            exerciseID: "test-exercise",
            date: daysAgo(daysBack),
            minReps: 6,
            maxReps: 10,
            sets: reps.map { LoggedSet(loadKg: loadKg, reps: $0) },
            rir: rir,
            isDeload: isDeload
        )
    }

    private func next(
        history: [LoggedExercise],
        isDeload: Bool = false,
        exercise: Exercise? = nil,
        prescription: Prescription? = nil,
        experience: Experience = .beginner
    ) -> SetTarget {
        Progression.next(
            exercise: exercise ?? self.exercise(),
            prescription: prescription ?? self.prescription,
            history: history,
            bodyWeightKg: 80,
            today: today,
            isDeload: isDeload,
            calendar: utc,
            experience: experience
        )
    }

    // MARK: - Progression

    @Test func firstSessionStartsFromBodyWeight() {
        let target = next(history: [])
        #expect(target == SetTarget(loadKg: 40, reps: 6, sets: 3))

        let returning = next(history: [], experience: .returning)
        #expect(returning.loadKg == 50)
        let experienced = next(history: [], experience: .experienced)
        #expect(experienced.loadKg == 60)

        let bodyweight = exercise(loadType: .bodyweight, startLoadFactor: 0)
        let unloaded = next(history: [], exercise: bodyweight)
        #expect(unloaded == SetTarget(loadKg: nil, reps: 6, sets: 3))
    }

    @Test func allSetsAtMaxWithRecoveryAddsOneStep() {
        let target = next(history: [session(daysAgo: 2, reps: [10, 10, 10], rir: 2)])
        #expect(target == SetTarget(loadKg: 62.5, reps: 6, sets: 3))
    }

    @Test func poundLoadsRepeatExactlyAndAlwaysMoveUp() throws {
        func shownLb(_ lb: Double, _ type: LoadType, reps: Int) throws -> Double {
            let history = [session(daysAgo: 2, reps: [reps, reps, reps], loadKg: UnitConverter.lbToKg(lb))]
            let kg = try #require(next(history: history, exercise: exercise(loadType: type)).loadKg)
            return UnitConverter.roundToStep(UnitConverter.kgToLb(kg), step: 5)
        }
        for type in [LoadType.barbell, .dumbbell] {
            for lb in stride(from: 5.0, through: 300, by: 5) {
                #expect(try shownLb(lb, type, reps: 8) == lb)
                #expect(try shownLb(lb, type, reps: 5) == lb)
                #expect(try shownLb(lb, type, reps: 10) == lb + 5)
            }
        }
    }

    @Test func fewSetsAtMaxDoNotAddLoad() {
        let target = next(history: [session(daysAgo: 2, reps: [10, 9, 8])])
        #expect(target == SetTarget(loadKg: 60, reps: 9, sets: 3))
    }

    @Test func failingCanBeSkippedWithZeroRIR() {
        let target = next(history: [session(daysAgo: 2, reps: [10, 10, 10], rir: 0)])
        #expect(target == SetTarget(loadKg: 60, reps: 10, sets: 3))
    }

    @Test func oneSessionUnderMinRepsKeepsLoad() {
        let target = next(history: [session(daysAgo: 2, reps: [5, 5, 4])])
        #expect(target == SetTarget(loadKg: 60, reps: 6, sets: 3))
    }

    @Test func twoSessionsUnderMinRepsReduceLoad() {
        let history = [
            session(daysAgo: 5, reps: [5, 5, 5]),
            session(daysAgo: 2, reps: [5, 5, 4])
        ]
        let target = next(history: history)
        #expect(target == SetTarget(loadKg: 55, reps: 6, sets: 3))
    }

    @Test func weekOffLowersLoad() {
        let target = next(history: [session(daysAgo: 8, reps: [10, 10, 10])])
        #expect(target == SetTarget(loadKg: 55, reps: 6, sets: 3))
    }

    @Test func longBreakLowersLoadMore() {
        // 60 x 0.8 = 48, rounded to the nearest 2.5 step (halves up) = 47.5.
        let target = next(history: [session(daysAgo: 28, reps: [10, 10, 10])])
        #expect(target == SetTarget(loadKg: 47.5, reps: 6, sets: 3))
    }

    @Test func deloadLowersLoadAndDropsASet() {
        let target = next(history: [session(daysAgo: 2, reps: [10, 10, 10])], isDeload: true)
        #expect(target == SetTarget(loadKg: 55, reps: 6, sets: 2))
    }

    @Test func deloadSessionsDoNotCountAsLastNormalSession() {
        let history = [
            session(daysAgo: 5, reps: [8, 8, 8]),
            session(daysAgo: 2, reps: [10, 10, 10], isDeload: true)
        ]
        let target = next(history: history)
        // Last normal session was 8/8/8, so 8 + 1 = 9 at the same load.
        #expect(target == SetTarget(loadKg: 60, reps: 9, sets: 3))
    }

    @Test func bodyweightAtMaxStaysAtMaxReps() {
        let bodyweight = exercise(loadType: .bodyweight, startLoadFactor: 0)
        let history = [session(daysAgo: 2, reps: [10, 10, 10], loadKg: nil)]
        let target = next(history: history, exercise: bodyweight)
        #expect(target == SetTarget(loadKg: nil, reps: 10, sets: 3))
    }

    @Test func bodyweightUnderMinRepsResetsReps() {
        let bodyweight = exercise(loadType: .bodyweight, startLoadFactor: 0)
        let history = [session(daysAgo: 2, reps: [5, 5, 4], loadKg: nil)]
        let target = next(history: history, exercise: bodyweight)
        #expect(target == SetTarget(loadKg: nil, reps: 6, sets: 3))
    }

    @Test func timedExerciseAddsFiveSeconds() {
        let timed = exercise(loadType: .bodyweight, startLoadFactor: 0, isTimed: true)
        let timedPrescription = Prescription(sets: 3, minReps: 20, maxReps: 60, targetRIR: nil, restSeconds: 60)
        let history = [session(daysAgo: 2, reps: [30, 32, 35], loadKg: nil, rir: nil)]
        let target = next(
            history: history,
            exercise: timed,
            prescription: timedPrescription
        )
        #expect(target == SetTarget(loadKg: nil, reps: 35, sets: 3))
    }

    // MARK: - Deload

    private func weekSessions(weeks: Range<Int>) -> [Date] {
        // Monday, Wednesday and Friday of each week.
        weeks.flatMap { week in
            [0, 2, 4].map { day(week * 7 + $0) }
        }
    }

    @Test func fifthTrainingWeekIsFollowedByDeloadWeek() {
        let sessions = weekSessions(weeks: 0..<5)
        let start = day(0)
        // Still in the fifth training week.
        #expect(!Deload.isDeload(programStart: start, sessions: sessions, today: day(32), calendar: utc))
        // The next calendar week is the deload week.
        #expect(Deload.isDeload(programStart: start, sessions: sessions, today: day(35), calendar: utc))
        #expect(Deload.isDeload(programStart: start, sessions: sessions, today: day(38), calendar: utc))
        // Once the deload week passes, counting starts again.
        #expect(!Deload.isDeload(programStart: start, sessions: sessions, today: day(42), calendar: utc))
    }

    @Test func deloadWeekResetsTheCount() {
        var sessions = weekSessions(weeks: 0..<5)
        sessions.append(day(35)) // one deload workout
        sessions.append(day(37))
        sessions.append(contentsOf: weekSessions(weeks: 6..<11))
        let start = day(0)
        #expect(Deload.isDeload(programStart: start, sessions: sessions, today: day(77), calendar: utc))
    }

    @Test func weekOffResetsTheCount() {
        var sessions = weekSessions(weeks: 0..<3)
        // A 10-day gap (days 18 to 28) already was a rest.
        sessions.append(contentsOf: weekSessions(weeks: 4..<6))
        let start = day(0)
        #expect(!Deload.isDeload(programStart: start, sessions: sessions, today: day(42), calendar: utc))
    }

    @Test func gapSinceLastWorkoutIsARest() {
        let sessions = weekSessions(weeks: 0..<5)
        let start = day(0)
        // Last workout was day 32; day 42 is 10 days later.
        #expect(!Deload.isDeload(programStart: start, sessions: sessions, today: day(42), calendar: utc))
    }

    @Test func sessionsBeforeStartAndEmptyHistoryDoNotCount() {
        let start = day(0)
        #expect(!Deload.isDeload(programStart: start, sessions: [], today: day(35), calendar: utc))
        let before = weekSessions(weeks: -5..<0)
        #expect(!Deload.isDeload(programStart: start, sessions: before, today: day(0), calendar: utc))
    }

    // MARK: - Personal records

    @Test func estimatedOneRepMax() {
        #expect(PersonalRecords.estimatedOneRepMax(loadKg: 100, reps: 5) == 116.7)
        #expect(PersonalRecords.estimatedOneRepMax(loadKg: 100, reps: 13) == nil)
        #expect(PersonalRecords.estimatedOneRepMax(loadKg: nil, reps: 5) == nil)
        #expect(PersonalRecords.estimatedOneRepMax(loadKg: 100, reps: 0) == nil)
    }

    @Test func firstSessionOfAnExerciseNeverSetsARecord() {
        let record = session(daysAgo: 0, reps: [10, 10, 10], loadKg: 100)
        #expect(PersonalRecords.new(in: [record], previous: []).isEmpty)
    }

    @Test func nothingComparableBeforeIsNotARecord() {
        let highReps = session(daysAgo: 5, reps: [15, 15, 15], loadKg: 40)
        let first = session(daysAgo: 0, reps: [10, 10, 10], loadKg: 50)
        #expect(PersonalRecords.new(in: [first], previous: [highReps]).isEmpty)
    }

    @Test func heavierEstimateIsARecord() {
        let prior = session(daysAgo: 5, reps: [5, 5, 5], loadKg: 100)
        let current = session(daysAgo: 0, reps: [5, 5, 5], loadKg: 102.5)
        let records = PersonalRecords.new(in: [current], previous: [prior])
        #expect(records == [
            PersonalRecord(exerciseID: "test-exercise", kind: .estimatedMax, value: 119.6, previous: 116.7)
        ])

        let equal = session(daysAgo: 0, reps: [5, 5, 5], loadKg: 100)
        #expect(PersonalRecords.new(in: [equal], previous: [prior]).isEmpty)
    }

    @Test func bodyweightComparesMostRepsInASet() {
        let prior = session(daysAgo: 5, reps: [12, 12, 12], loadKg: nil)
        let current = session(daysAgo: 0, reps: [10, 15, 14], loadKg: nil)
        let records = PersonalRecords.new(in: [current], previous: [prior])
        #expect(records == [
            PersonalRecord(exerciseID: "test-exercise", kind: .reps, value: 15, previous: 12)
        ])

        let lower = session(daysAgo: 0, reps: [10, 11, 11], loadKg: nil)
        #expect(PersonalRecords.new(in: [lower], previous: [prior]).isEmpty)
    }
}
