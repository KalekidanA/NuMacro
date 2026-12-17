// Tests/TodayViewModelTests.swift — Today shows and reads weights in the chosen unit, and saves kg.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct TodayViewModelTests {
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private func makeModel(units: UnitSystem) throws -> AppModel {
        let defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true),
            health: FakeHealth(), defaults: defaults, calendar: .current
        )
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180, startWeightKg: 80, goal: .buildMuscle, unitSystem: units, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        return model
    }

    @Test func poundsAreShownAndKilogramsAreSaved() async throws {
        let model = try makeModel(units: .imperial)
        let viewModel = TodayViewModel(model: model, now: { start })
        #expect(viewModel.trendWeightText == 176.4.formatted(.number.precision(.fractionLength(1))))
        #expect(viewModel.trendWeightUnit == "lb")
        viewModel.prepareEntry()
        #expect(viewModel.weightInput == "176.4")

        viewModel.weightInput = "165"
        #expect(await viewModel.logWeight())
        let saved = try #require(model.samples.last?.kg)
        #expect(abs(saved - 74.8427) < 0.001)
    }

    @Test func errorNamesTheRangeInTheChosenUnit() async throws {
        let pounds = TodayViewModel(model: try makeModel(units: .imperial), now: { start })
        pounds.weightInput = "900"
        #expect(await pounds.logWeight() == false)
        #expect(pounds.errorMessage?.contains("between 44 and 880 lb") == true)

        let kilograms = TodayViewModel(model: try makeModel(units: .metric), now: { start })
        kilograms.weightInput = "900"
        #expect(await kilograms.logWeight() == false)
        #expect(kilograms.errorMessage?.contains("between 20 and 400 kg") == true)
    }

    @Test func changingUnitsDoesNotRestartThePlan() throws {
        let model = try makeModel(units: .imperial)
        let later = start.addingTimeInterval(5 * 86_400)
        let viewModel = TodayViewModel(model: model, now: { later })
        var edited = try #require(model.profile)
        edited.unitSystem = .metric
        try model.updateProfile(edited, now: later)
        #expect(viewModel.dayNumber == 6)
        #expect(viewModel.trendWeightUnit == "kg")
        #expect(model.profile?.startWeightKg == 80)
    }
}
