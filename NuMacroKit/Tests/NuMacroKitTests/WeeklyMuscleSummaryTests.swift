// NuMacroKit/Tests/NuMacroKitTests/WeeklyMuscleSummaryTests.swift — weekly sets per muscle, levels and summary lines.
import Foundation
import Testing
@testable import NuMacroKit

struct WeeklyMuscleSummaryTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private func log(
        _ exerciseID: String,
        sets: Int,
        finished: Date?,
        started: Date? = nil
    ) -> WorkoutLog {
        let loggedSets = (0..<sets).map { _ in LoggedSet(loadKg: 60, reps: 8) }
        return WorkoutLog(
            startedAt: started ?? finished ?? .distantPast,
            finishedAt: finished,
            logged: loggedSets.isEmpty ? [] : [
                LoggedExercise(
                    exerciseID: exerciseID,
                    date: finished ?? .distantPast,
                    minReps: 8,
                    maxReps: 12,
                    sets: loggedSets
                )
            ]
        )
    }

    private func exercise(_ id: String, primary: MuscleGroup, secondary: [MuscleGroup] = []) -> Exercise {
        Exercise(
            id: id,
            name: id,
            pattern: .horizontalPush,
            primary: primary,
            secondary: secondary,
            loadType: .barbell,
            equipment: [.fullGym],
            isCompound: true,
            cue: "Test"
        )
    }

    private func plan(_ ids: [String]) -> Program {
        Program(
            split: .fullBody,
            days: [
                ProgramDay(
                    index: 0,
                    kind: .fullBodyA,
                    exercises: ids.map {
                        PlannedExercise(
                            exerciseID: $0,
                            prescription: Prescription(sets: 3, minReps: 8, maxReps: 12, targetRIR: 2, restSeconds: 90)
                        )
                    }
                )
            ]
        )
    }

    private func bannedWords(in text: String) -> [String] {
        let words = text.lowercased()
            .split { !$0.isLetter }
            .map(String.init)
        let banned: Set<String> = ["miss", "behind", "failed", "should"]
        return words.filter { banned.contains($0) }
    }

    @Test func threeSetsOfBarbellBackSquat() throws {
        let catalog = try ExerciseCatalog.load()
        let today = date(2026, 12, 18)
        let workout = log("barbell-back-squat", sets: 3, finished: date(2026, 12, 16))
        let summary = WeeklyMuscleSummary.make(
            workouts: [workout],
            catalog: catalog,
            plan: plan(["barbell-back-squat"]),
            today: today,
            calendar: calendar
        )
        #expect(summary.sets[.quads] == 3.0)
        #expect(summary.sets[.glutes] == 1.5)
        #expect(summary.sets[.core] == 1.5)
        #expect(summary.sets[.chest] == 0)
        #expect(summary.sets.count == MuscleGroup.allCases.count)
        #expect(summary.levels.count == MuscleGroup.allCases.count)
    }

    @Test func levelsAtEachRange() throws {
        let catalog = [exercise("chest-press", primary: .chest)]
        let today = date(2026, 12, 18)
        let program = plan(["chest-press"])

        func level(sets: Int) -> WeeklyMuscleSummary.Level {
            let summary = WeeklyMuscleSummary.make(
                workouts: sets == 0 ? [] : [log("chest-press", sets: sets, finished: date(2026, 12, 16))],
                catalog: catalog,
                plan: program,
                today: today,
                calendar: calendar
            )
            return summary.levels[.chest] ?? .none
        }

        #expect(level(sets: 0) == .none)
        #expect(level(sets: 10) == .onTarget)
        #expect(level(sets: 21) == .above)
        #expect(level(sets: 4) == .building)
        #expect(level(sets: 7) == .building)
        #expect(level(sets: 8) == .onTarget)
        #expect(level(sets: 20) == .onTarget)
    }

    @Test func halfSetsGiveLight() throws {
        let catalog = [
            exercise("chest-press", primary: .chest),
            exercise("plank", primary: .core, secondary: [.chest])
        ]
        let workouts = [
            log("chest-press", sets: 3, finished: date(2026, 12, 15)),
            log("plank", sets: 1, finished: date(2026, 12, 16))
        ]
        let summary = WeeklyMuscleSummary.make(
            workouts: workouts,
            catalog: catalog,
            plan: plan(["chest-press"]),
            today: date(2026, 12, 18),
            calendar: calendar
        )
        #expect(summary.sets[.chest] == 3.5)
        #expect(summary.levels[.chest] == .light)
        #expect(summary.sets[.core] == 1.0)
    }

    @Test func lastSundayDoesNotCountOnMonday() throws {
        let catalog = [exercise("chest-press", primary: .chest)]
        let lastSunday = log("chest-press", sets: 5, finished: date(2026, 12, 13, 18))
        let monday = date(2026, 12, 14, 9)

        let beforeAnyWorkout = WeeklyMuscleSummary.make(
            workouts: [lastSunday],
            catalog: catalog,
            plan: plan(["chest-press"]),
            today: monday,
            calendar: calendar
        )
        #expect(beforeAnyWorkout.sets[.chest] == 0)
        #expect(beforeAnyWorkout.levels[.chest] == WeeklyMuscleSummary.Level.none)

        let todaysWorkout = log("chest-press", sets: 2, finished: date(2026, 12, 14, 8))
        let withMonday = WeeklyMuscleSummary.make(
            workouts: [lastSunday, todaysWorkout],
            catalog: catalog,
            plan: plan(["chest-press"]),
            today: monday,
            calendar: calendar
        )
        #expect(withMonday.sets[.chest] == 2)
    }

    @Test func sundayStillCounts() throws {
        let catalog = [exercise("chest-press", primary: .chest)]
        let sunday = log("chest-press", sets: 10, finished: date(2026, 12, 20, 18))
        let summary = WeeklyMuscleSummary.make(
            workouts: [sunday],
            catalog: catalog,
            plan: plan(["chest-press"]),
            today: date(2026, 12, 14),
            calendar: calendar
        )
        #expect(summary.sets[.chest] == 10)
        #expect(summary.levels[.chest] == .onTarget)
    }

    @Test func unfinishedWorkoutDoesNotCount() throws {
        let catalog = [exercise("chest-press", primary: .chest)]
        let running = log("chest-press", sets: 10, finished: nil, started: date(2026, 12, 18, 9))
        let summary = WeeklyMuscleSummary.make(
            workouts: [running],
            catalog: catalog,
            plan: plan(["chest-press"]),
            today: date(2026, 12, 18),
            calendar: calendar
        )
        #expect(summary.sets[.chest] == 0)
        #expect(summary.levels[.chest] == WeeklyMuscleSummary.Level.none)
    }

    @Test func summaryLinesInCoachingOrder() throws {
        let catalog = [
            exercise("chest-press", primary: .chest),
            exercise("back-row", primary: .back),
            exercise("leg-curl", primary: .hamstrings),
            exercise("calf-raise", primary: .calves)
        ]
        let program = plan(["chest-press", "back-row", "leg-curl", "calf-raise"])
        let workouts = [
            log("chest-press", sets: 10, finished: date(2026, 12, 15)),
            log("leg-curl", sets: 2, finished: date(2026, 12, 16))
        ]
        let summary = WeeklyMuscleSummary.make(
            workouts: workouts,
            catalog: catalog,
            plan: program,
            today: date(2026, 12, 18),
            calendar: calendar
        )
        #expect(summary.lines == [
            "Chest: 10 sets, on target",
            "Hamstrings: 2 of 8 sets so far",
            "Back and calves not trained yet this week"
        ])
    }

    @Test func atMostThreeLinesAndCalmWords() throws {
        let catalog = [
            exercise("chest-press", primary: .chest),
            exercise("back-row", primary: .back),
            exercise("shoulder-press", primary: .shoulders),
            exercise("biceps-curl", primary: .biceps),
            exercise("calf-raise", primary: .calves),
            exercise("leg-curl", primary: .hamstrings)
        ]
        let ids = catalog.map(\.id)
        let workouts = [
            log("chest-press", sets: 12, finished: date(2026, 12, 15)),
            log("back-row", sets: 10, finished: date(2026, 12, 16)),
            log("shoulder-press", sets: 8, finished: date(2026, 12, 17)),
            log("biceps-curl", sets: 2, finished: date(2026, 12, 17)),
            log("calf-raise", sets: 3, finished: date(2026, 12, 18))
        ]
        let summary = WeeklyMuscleSummary.make(
            workouts: workouts,
            catalog: catalog,
            plan: plan(ids),
            today: date(2026, 12, 18),
            calendar: calendar
        )
        #expect(summary.lines.count <= 3)
        #expect(summary.lines == [
            "Chest: 12 sets, on target",
            "Back: 10 sets, on target",
            "Shoulders: 8 sets, on target"
        ])
        for line in summary.lines {
            #expect(!line.contains("—"))
            #expect(bannedWords(in: line).isEmpty)
        }
    }

    @Test func emptyWeekWithPlanMentionsPlannedGroups() throws {
        let catalog = [
            exercise("chest-press", primary: .chest),
            exercise("calf-raise", primary: .calves)
        ]
        let summary = WeeklyMuscleSummary.make(
            workouts: [],
            catalog: catalog,
            plan: plan(["chest-press", "calf-raise"]),
            today: date(2026, 12, 18),
            calendar: calendar
        )
        #expect(summary.lines == ["Chest and calves not trained yet this week"])
        #expect(summary.sets.values.allSatisfy { $0 == 0 })
        #expect(summary.levels.values.allSatisfy { $0 == .none })
    }
}
