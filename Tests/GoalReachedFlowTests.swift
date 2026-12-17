// Tests/GoalReachedFlowTests.swift — reaching the goal weight: the note on Today and each choice.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct GoalReachedFlowTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC
    private var today: Date { day(9) }

    private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

    /// Losing from 82 kg to 76 kg, with a trend of 75.8 kg.
    private func makeReachedModel() async throws -> AppModel {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: FakeHealth(), defaults: defaults, calendar: .current
        )
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 82, goal: .loseFat, targetWeightKg: 76, unitSystem: .metric, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        for offset in 6..<9 { try await model.logWeight(kg: 75.8, date: day(offset)) }
        return model
    }

    @Test func noteUsesTheUsersNumbersAndChangesNothing() async throws {
        let model = try await makeReachedModel()
        let viewModel = TodayViewModel(model: model, now: { today })
        let text = viewModel.goalReachedText(try #require(viewModel.goalReached))
        #expect(text.contains(UnitSystem.metric.weightText(kg: 75.8)))
        #expect(text.contains(UnitSystem.metric.weightText(kg: 6.2, trimmed: true) + " down"))
        #expect(model.profile?.goal == .loseFat)
        #expect(model.profile?.startDate == start)
    }

    @Test func switchingToMaintainRestartsWithTheCaloriesShown() async throws {
        let model = try await makeReachedModel()
        let viewModel = TodayViewModel(model: model, now: { today })
        let promised = try #require(model.maintainTargets(on: today)?.calories)
        #expect(viewModel.maintainText.contains(promised.formatted()))
        viewModel.switchToMaintain()
        #expect(model.profile?.goal == .maintain)
        #expect(model.profile?.targetWeightKg == nil)
        #expect(abs((model.profile?.startWeightKg ?? 0) - 75.8) < 0.001)
        #expect(viewModel.dayNumber == 1)
        #expect(model.targets(on: today)?.calories == promised)
        #expect(viewModel.goalReached == nil)
    }

    @Test func keepGoingKeepsThePlanAndSurvivesOtherEdits() async throws {
        let model = try await makeReachedModel()
        let viewModel = TodayViewModel(model: model, now: { today })
        viewModel.keepGoing()
        #expect(viewModel.goalReached == nil)
        #expect(model.profile?.targetWeightKg == 76)
        #expect(model.profile?.startDate == start)

        let profile = try #require(model.profile)
        var draft = OnboardingDraft(profile: profile)
        #expect(draft.problem(for: .aboutYou) == nil)
        draft.lifestyle = .active
        try model.updateProfile(try #require(draft.applying(to: profile)), now: today)
        #expect(viewModel.goalReached == nil)
    }

    @Test func aNewGoalWeightIsCheckedAgainstTodaysWeight() async throws {
        let model = try await makeReachedModel()
        let profile = try #require(model.profile)
        var draft = OnboardingDraft(profile: profile, weightKg: model.currentWeightKg)
        draft.targetWeightText = "78" // Under the 82 kg start, over today's 75.8 kg.
        #expect(draft.problem(for: .goal) != nil)
        draft.goal = .buildMuscle
        #expect(draft.problem(for: .goal) == nil)
        #expect(draft.applying(to: profile)?.startWeightKg == 82)

        draft.goal = .loseFat
        draft.targetWeightText = "73"
        #expect(draft.problem(for: .goal) == nil)
        try model.updateProfile(try #require(draft.applying(to: profile)), now: today)
        #expect(model.goalReached(on: today) == nil)
        #expect(model.profile?.startDate == start)
    }
}
