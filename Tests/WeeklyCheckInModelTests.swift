// Tests/WeeklyCheckInModelTests.swift — logged food feeding the weekly check, chart adherence and the check-in.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct WeeklyCheckInModelTests {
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

    private func relaunch() throws -> AppModel {
        try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar, now: start)
    }

    /// 14 days holding 80 kg, eating `extra` kcal more than the target each day.
    private func makeModel(extra: Double) async throws -> AppModel {
        let model = try relaunch()
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180, startWeightKg: 80, goal: .maintain, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        let target = try #require(model.targets(on: start))
        for offset in 0..<14 {
            try model.quickAdd(
                name: "Food", nutrients: Nutrients(
                    kcal: Double(target.calories) + extra, protein: Double(target.proteinGrams), carbs: 0, fat: 0
                ),
                meal: .lunch, on: day(offset), now: day(offset)
            )
            try await model.logWeight(kg: 80, date: day(offset))
        }
        try await model.logWeight(kg: 80, date: day(14))
        return model
    }

    @Test func intakeDaysAddUpEachDay() async throws {
        let model = try await makeModel(extra: 0)
        let target = try #require(model.dayTarget(on: day(3), now: day(14)))
        try model.quickAdd(
            name: "Snack", nutrients: Nutrients(kcal: 100, protein: 5, carbs: 0, fat: 0),
            meal: .snack, on: day(3), now: day(14)
        )
        let days = model.intakeDays(on: day(5))
        #expect(days.map(\.day) == (0...5).map { calendar.startOfDay(for: day($0)) })
        #expect(days[3].kcal == Double(target.calories) + 100)
        #expect(days[3].target == target)
    }

    @Test func weeklyCheckLearnsFromLoggedFood() async throws {
        let model = try await makeModel(extra: 200)
        let before = try #require(model.targets(on: day(14))).calories
        let result = try model.runWeeklyCheck(today: day(14))
        #expect(result == WeeklyAdjustment(offsetKcal: 100, reason: .expenditureHigher))

        let checkIn = try #require(model.weeklyCheckIn(on: day(14)))
        #expect(checkIn.daysLogged == 7)
        #expect(checkIn.daysNearCalories == 7)
        #expect(checkIn.daysProteinMet == 7)
        #expect(checkIn.caloriesBefore == before)
        #expect(checkIn.caloriesNow == before + 100)
        #expect(checkIn.caloriesNow == model.targets(on: day(14))?.calories)
    }

    @Test func weightChartUsesFoodAndWorkouts() async throws {
        let model = try await makeModel(extra: 0)
        let training = model.trainingAdherence(on: day(14))
        let expected = training.map { ($0 + 1) / 2 } ?? 1
        #expect(model.planAdherence(on: day(14)) == expected)
        // Too few logged days: workouts only.
        #expect(model.planAdherence(on: day(5)) == model.trainingAdherence(on: day(5)))
    }

    @Test func checkInShowsOnceUntilTheNextCheck() async throws {
        let model = try await makeModel(extra: 200)
        #expect(model.weeklyCheckIn(on: day(14)) == nil)
        try model.runWeeklyCheck(today: day(14))
        #expect(model.weeklyCheckIn(on: day(14)) != nil)
        #expect(model.weeklyCheckIn(on: day(22)) == nil)

        model.markCheckInSeen()
        #expect(model.weeklyCheckIn(on: day(14)) == nil)
        let reopened = try relaunch()
        #expect(reopened.latestAdjustment != nil)
        #expect(reopened.weeklyCheckIn(on: day(14)) == nil)

        for offset in 15..<22 { try await reopened.logWeight(kg: 80, date: day(offset)) }
        try reopened.runWeeklyCheck(today: day(21))
        let next = try #require(reopened.weeklyCheckIn(on: day(21)))
        #expect(next.weekNumber == 3)
        #expect(reopened.latestCheck?.previousOffsetKcal == 100)
    }

    @Test func newGoalAndDeleteForgetTheSeenMark() async throws {
        let model = try await makeModel(extra: 200)
        try model.runWeeklyCheck(today: day(14))
        model.markCheckInSeen()
        #expect(model.seenCheckInWeek == 2)
        var edited = try #require(model.profile)
        edited.goal = .buildMuscle
        try model.updateProfile(edited, now: day(14))
        #expect(model.seenCheckInWeek == nil)
        #expect(try relaunch().seenCheckInWeek == nil)

        for offset in 15..<29 { try await model.logWeight(kg: 80, date: day(offset)) }
        try model.runWeeklyCheck(today: day(28))
        model.markCheckInSeen()
        #expect(model.seenCheckInWeek != nil)
        try await model.deleteAllData()
        #expect(model.seenCheckInWeek == nil)
        #expect(try relaunch().seenCheckInWeek == nil)
    }
}
