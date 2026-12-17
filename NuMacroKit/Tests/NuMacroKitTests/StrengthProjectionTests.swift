// NuMacroKit/Tests/NuMacroKitTests/StrengthProjectionTests.swift — workout adherence and the strength lines.
import Foundation
import Testing
@testable import NuMacroKit

struct StrengthProjectionTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

    private func profile(_ experience: Experience = .experienced, goal: Goal = .buildMuscle) -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, experience: experience, goal: goal, startDate: start
        )
    }

    private func lift(_ id: String, _ pattern: MovementPattern) -> Exercise {
        Exercise(
            id: id, name: id, pattern: pattern, primary: .quads, loadType: .barbell,
            equipment: [.fullGym], isCompound: true, startLoadFactor: 0.5, cue: "Brace."
        )
    }

    private func log(_ id: String, _ offset: Int, kg: Double?, reps: Int = 6, isDeload: Bool = false) -> LoggedExercise {
        LoggedExercise(
            exerciseID: id, date: day(offset), minReps: 6, maxReps: 10,
            sets: [LoggedSet(loadKg: kg, reps: reps)], isDeload: isDeload
        )
    }

    private func make(
        _ logs: [LoggedExercise], profile: UserProfile? = nil, current: Set<String> = [],
        adherence: Double? = nil, today: Int = 30
    ) -> [StrengthLift] {
        StrengthProjection.make(
            profile: profile ?? self.profile(), logs: logs,
            catalog: [lift("row", .horizontalPull), lift("squat-a", .squat), lift("squat-b", .squat), lift("curl", .elbowFlexion)],
            currentIDs: current, adherence: adherence, today: day(today), calendar: utc
        )
    }

    // MARK: Adherence

    private func adherence(_ offsets: [Int], perWeek: Int = 4, today: Int) -> Double? {
        StrengthProjection.adherence(
            workouts: offsets.map(day), planStart: start, workoutsPerWeek: perWeek, today: day(today), calendar: utc
        )
    }

    @Test func adherenceIsDoneOverPlanned() {
        #expect(adherence([0, 2, 7, 9], today: 14) == 0.5)
        #expect(adherence([0, 1, 2, 3, 4, 5, 6], today: 7) == 1)
        // Counted from the first workout, so starting late costs nothing.
        #expect(adherence([20, 22, 27, 29], today: 34) == 0.5)
    }

    @Test func adherenceNeedsAWorkoutAndAWeek() {
        #expect(adherence([], today: 30) == nil)
        #expect(adherence([0, 2], today: 6) == nil)
        #expect(adherence([-10, -5], today: 14) == nil)
        #expect(adherence([0], perWeek: 0, today: 14) == nil)
    }

    // MARK: Lines

    @Test func fullPlanFollowsExperienceThenSlowsDown() throws {
        // 100 kg x 6 is an estimated max of 120. Experienced: 0.5% a week, half of that after week 12.
        let points = try #require(make([log("squat-a", 0, kg: 100)], today: 140).first?.points)
        #expect(points.count == 21)
        #expect(abs(points[12].fullPlanKg - 127.2) < 1e-9)
        #expect(abs(points[20].fullPlanKg - 129.6) < 1e-9)
        #expect(points.allSatisfy { $0.noChangeKg == 120 })
    }

    @Test func losingFatHalvesTheRate() {
        #expect(StrengthProjection.weeklyRate(experience: .beginner, goal: .strength) == 0.015)
        #expect(StrengthProjection.weeklyRate(experience: .beginner, goal: .loseFat) == 0.0075)
    }

    @Test func yourPaceFollowsAdherenceThenMixesInTheObservedRate() throws {
        func paceAtWeekTen(_ logs: [LoggedExercise], _ adherence: Double?) throws -> Double {
            try #require(make(logs, adherence: adherence).first?.points[10].yourPaceKg)
        }
        let one = [log("squat-a", 0, kg: 100)]
        #expect(abs(try paceAtWeekTen(one, nil) - 126) < 1e-9)
        #expect(abs(try paceAtWeekTen(one, 0.5) - 123) < 1e-9)
        #expect(abs(try paceAtWeekTen(one, 0) - 120) < 1e-9)
        // No measured gain in 14 days: halfway between the plan and flat.
        let flat = [0, 7, 14].map { log("squat-a", $0, kg: 100) }
        #expect(abs(try paceAtWeekTen(flat, 1) - 123) < 1e-9)
        // 13 days aren't enough to measure.
        let short = [0, 7, 13].map { log("squat-a", $0, kg: 100) }
        #expect(abs(try paceAtWeekTen(short, 1) - 126) < 1e-9)
    }

    @Test func aFastStartOrADropStaysWithinLimits() throws {
        let fast = [log("squat-a", 0, kg: 50), log("squat-a", 7, kg: 70), log("squat-a", 14, kg: 90)]
        let up = try #require(make(fast).first?.points[10])
        #expect(abs(up.yourPaceKg - 66) < 1e-9) // 60 + 2 x 0.3 x 10
        let drop = [log("squat-a", 0, kg: 90), log("squat-a", 7, kg: 70), log("squat-a", 14, kg: 50)]
        let down = try #require(make(drop).first?.points[10])
        #expect(abs(down.yourPaceKg - 102.6) < 1e-9) // 108 - 0.54 x 10
    }

    // MARK: Choosing lifts

    @Test func oneLiftPerMainPatternInOrder() {
        let lifts = make([
            log("row", 0, kg: 50), log("curl", 0, kg: 15),
            log("squat-a", 1, kg: 80), log("squat-b", 2, kg: 60), log("squat-b", 5, kg: 60)
        ])
        #expect(lifts.map(\.exerciseID) == ["squat-b", "row"])
        #expect(lifts.first?.sessions.map(\.week) == [0, 3.0 / 7])
    }

    @Test func liftInTheProgramWinsAndTiesKeepTheFirstOne() {
        let logs = [log("squat-a", 0, kg: 80), log("squat-a", 3, kg: 80), log("squat-b", 5, kg: 60)]
        #expect(make(logs, current: ["squat-b"]).map(\.exerciseID) == ["squat-b"])
        #expect(make([logs[0], logs[2]], current: ["squat-a", "squat-b"]).map(\.exerciseID) == ["squat-a"])
    }

    @Test func leavesOutDeloadsOldPlansAndSetsWithoutAnEstimate() {
        #expect(make([
            log("squat-a", -3, kg: 100), log("squat-a", 1, kg: 90, isDeload: true),
            log("squat-a", 2, kg: 60, reps: 15), log("squat-a", 3, kg: nil)
        ]).isEmpty)
    }
}
