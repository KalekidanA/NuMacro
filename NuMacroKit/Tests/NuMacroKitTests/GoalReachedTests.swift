// NuMacroKit/Tests/NuMacroKitTests/GoalReachedTests.swift — when the goal weight counts as reached, and the chart past the planned weeks.
import Foundation
import Testing
@testable import NuMacroKit

struct GoalReachedTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

    private func profile(_ goal: Goal, from kg: Double, to target: Double?, height: Double = 180) -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: height,
            startWeightKg: kg, goal: goal, targetWeightKg: target, startDate: start
        )
    }

    private func steady(_ kg: Double, days: Range<Int> = 0..<5) -> [WeightSample] {
        days.map { WeightSample(date: day($0), kg: kg) }
    }

    private func check(_ profile: UserProfile, _ samples: [WeightSample]) -> GoalReached? {
        GoalReached.check(profile: profile, samples: samples, today: day(10), calendar: utc)
    }

    @Test func reachedWhenLosing() throws {
        let result = try #require(check(profile(.loseFat, from: 82, to: 76), steady(75.8)))
        #expect(result.goalKg == 76)
        #expect(abs(result.trendKg - 75.8) < 1e-9)
        #expect(abs(result.changeKg + 6.2) < 1e-9)
        #expect(result.canKeepGoing)
        #expect(check(profile(.loseFat, from: 82, to: 76), steady(76.2)) == nil)
    }

    @Test func reachedWhenGaining() {
        #expect(check(profile(.buildMuscle, from: 76, to: 80), steady(80.1)) != nil)
        #expect(check(profile(.buildMuscle, from: 76, to: 80), steady(79.8)) == nil)
        // Reads the same as the goal at one decimal.
        #expect(check(profile(.buildMuscle, from: 76, to: 80), steady(79.96)) != nil)
    }

    @Test func needsAGoalWeightAndADirection() {
        #expect(check(profile(.loseFat, from: 82, to: nil), steady(70)) == nil)
        #expect(check(profile(.maintain, from: 82, to: 76), steady(70)) == nil)
    }

    @Test func losingWithoutAGoalWeightStopsAtAHealthyWeight() throws {
        // BMI 18.5 at 180 cm is 59.94 kg.
        #expect(check(profile(.loseFat, from: 66, to: nil), steady(60.5)) == nil)
        let result = try #require(check(profile(.loseFat, from: 66, to: nil), steady(59.9)))
        #expect(abs(result.goalKg - 59.94) < 1e-9)
        #expect(result.canKeepGoing == false)
        #expect(check(profile(.buildMuscle, from: 50, to: nil), steady(55)) == nil)
    }

    @Test func needsThreeWeighInDaysSinceThePlanStarted() {
        let plan = profile(.loseFat, from: 82, to: 76)
        #expect(check(plan, steady(75, days: 0..<2)) == nil)
        #expect(check(plan, steady(75, days: -20..<0)) == nil)
        #expect(check(plan, steady(75, days: 0..<3)) != nil)
    }

    @Test func keepGoingHidesItOnlyForThatGoalWeight() {
        var plan = profile(.loseFat, from: 82, to: 76)
        plan.keptGoingPastKg = 76
        #expect(check(plan, steady(75)) == nil)
        plan.targetWeightKg = 75.5
        #expect(check(plan, steady(75)) != nil)
    }

    @Test func keepGoingStopsAtAHealthyWeight() throws {
        // BMI 18.5 at 180 cm is 59.94 kg.
        var plan = profile(.loseFat, from: 66, to: 60)
        plan.keptGoingPastKg = 60
        let result = try #require(check(plan, steady(59.5)))
        #expect(result.canKeepGoing == false)
    }

    @Test func keptGoingSurvivesSavingAndOldProfilesDecode() throws {
        var plan = profile(.loseFat, from: 82, to: 76)
        let old = try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(plan))
        #expect(old.keptGoingPastKg == nil)
        plan.keptGoingPastKg = 76
        #expect(try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(plan)) == plan)
    }

    @Test func chartReachesTodayPastThePlannedWeeks() {
        let plan = profile(.loseFat, from: 82, to: nil) // planned: 12 weeks
        let targets = Targets.make(profile: plan, weightKg: 82, on: start, calendar: utc)
        func lastWeek(_ today: Int) -> Int? {
            ThreePathProjection.make(
                profile: plan, samples: [], targets: targets, today: day(today), calendar: utc
            ).last?.week
        }
        #expect(lastWeek(0) == 12)
        #expect(lastWeek(84) == 12)
        #expect(lastWeek(99) == 15)
    }
}
