// Tests/AppModelTests.swift — saving, Health sync and the weekly check, on an in-memory database.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct AppModelTests {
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

    private func makeModel(_ health: FakeHealth = FakeHealth()) throws -> AppModel {
        try AppModel(container: container, health: health, defaults: defaults, calendar: calendar)
    }

    private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

    private func profile(goal: Goal = .buildMuscle) -> UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180, startWeightKg: 80, goal: goal, startDate: start
        )
    }

    private func scale(_ uuid: String, _ kg: Double, _ date: Date) -> HealthWeight {
        HealthWeight(uuid: uuid, date: date, kg: kg, isFromThisApp: false)
    }

    @Test func profileSurvivesRelaunch() throws {
        let saved = profile()
        try makeModel().completeOnboarding(saved, termsVersion: "1.0", now: start)
        let relaunched = try makeModel()
        #expect(relaunched.profile == saved)
        #expect(relaunched.currentWeightKg == 80)
        let expected = Targets.make(profile: saved, weightKg: 80, offsetKcal: 0, on: start, calendar: calendar)
        #expect(relaunched.targets(on: start)?.calories == expected.calories)
    }

    @Test func importsHealthWeightsOnceAndKeepsAnchor() async throws {
        let health = FakeHealth()
        let model = try makeModel(health)
        let anchor = Data([1])
        let changes = HealthWeightChanges(
            added: [scale("b", 81, day(1)), scale("a", 80, day(0)), scale("luggage", 9, day(1))],
            deletedUUIDs: [], anchor: anchor
        )
        await health.enqueue(changes)
        try await model.connectHealth()
        #expect(model.samples.map(\.kg) == [80, 81])
        #expect(await health.isObserving)

        await health.enqueue(changes)
        await health.fireObserver()
        #expect(model.samples.count == 2)
        #expect(await health.receivedAnchors == [nil, anchor])
    }

    @Test func deletingInHealthRemovesTheWeighIn() async throws {
        let health = FakeHealth()
        let model = try makeModel(health)
        await health.enqueue(HealthWeightChanges(added: [scale("a", 80, day(0)), scale("b", 81, day(1))], deletedUUIDs: []))
        try await model.connectHealth()
        await health.enqueue(HealthWeightChanges(added: [], deletedUUIDs: ["a"]))
        await model.syncWeights()
        #expect(model.samples.map(\.kg) == [81])
    }

    @Test func ownWeighInIsNotDuplicatedAndDoesNotMoveAnchor() async throws {
        let health = FakeHealth()
        let model = try makeModel(health)
        try await model.connectHealth()
        try await model.logWeight(kg: 80.5, date: day(0))
        let echo = HealthWeight(uuid: "own-1", date: day(0), kg: 80.5, isFromThisApp: true)
        await health.enqueue(HealthWeightChanges(added: [echo], deletedUUIDs: [], anchor: Data([7])))
        await model.syncWeights()
        await model.syncWeights()
        #expect(model.samples == [WeightSample(date: day(0), kg: 80.5, source: .manual)])
        #expect(await health.receivedAnchors == [nil, nil, nil])
    }

    @Test func weighInsAreKeptWhenHealthCannotBeWritten() async throws {
        let model = try makeModel(FakeHealth(allowsWriting: false))
        try await model.connectHealth()
        try await model.logWeight(kg: 80, date: day(0))
        try await model.logWeight(kg: 81, date: day(1))
        #expect(try makeModel().samples.map(\.kg) == [80, 81])
    }

    @Test func weeklyCheckSavesOncePerWeek() async throws {
        let model = try makeModel()
        try model.completeOnboarding(profile(), termsVersion: "1.0", now: start)
        #expect(try model.runWeeklyCheck(today: start)?.reason == .needMoreWeighIns)
        #expect(model.latestAdjustment == nil)

        for offset in 0..<14 { try await model.logWeight(kg: 80, date: day(offset)) }
        let first = try #require(try model.runWeeklyCheck(today: day(13)))
        #expect(first.offsetKcal == 100)
        #expect(model.latestAdjustment == first)
        #expect(try model.runWeeklyCheck(today: day(13))?.reason == .alreadyAdjusted)
        #expect(try makeModel().latestAdjustment == first)
    }

    @Test func newGoalRestartsThePlan() async throws {
        let model = try makeModel()
        try model.completeOnboarding(profile(), termsVersion: "1.0", now: start)
        for offset in 0..<14 { try await model.logWeight(kg: 82, date: day(offset)) }
        try model.runWeeklyCheck(today: day(13))

        var edited = try #require(model.profile)
        edited.name = "Sam"
        try model.updateProfile(edited, now: day(13))
        #expect(model.latestAdjustment != nil)
        #expect(model.profile?.startDate == start)

        edited.goal = .loseFat
        try model.updateProfile(edited, now: day(13))
        #expect(model.latestAdjustment == nil)
        #expect(model.profile?.startDate == day(13))
        #expect(abs((model.profile?.startWeightKg ?? 0) - 82) < 0.001)
    }

    @Test func deleteAllDataDisconnectsHealth() async throws {
        let health = FakeHealth()
        let model = try makeModel(health)
        try model.completeOnboarding(profile(), termsVersion: "1.0", now: start)
        await health.enqueue(HealthWeightChanges(added: [scale("a", 80, day(0))], deletedUUIDs: [], anchor: Data([1])))
        try await model.connectHealth()
        try await model.deleteAllData()
        #expect(model.profile == nil)
        #expect(model.samples.isEmpty)
        #expect(model.healthStatus == .notConnected)
        #expect(await health.isObserving == false)
        #expect(try makeModel().healthStatus == .notConnected)
    }
}
