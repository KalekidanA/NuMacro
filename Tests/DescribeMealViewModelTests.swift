// Tests/DescribeMealViewModelTests.swift — describing a meal, fixing the foods found and logging them, with a fake model.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

struct FakeDescriber: MealDescribing {
    struct Refused: Error {}

    var isAvailable = true
    /// Nil fails like a refusal.
    var answer: [DescribedItem]?

    func items(in text: String) async throws -> [DescribedItem] {
        guard let answer else { throw Refused() }
        return answer
    }
}

@MainActor
struct DescribeMealViewModelTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC
    private let eggsAndToast = [
        DescribedItem(food: "eggs", quantity: 2), DescribedItem(food: "toast", quantity: 1)
    ]

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        calendar = utc
    }

    private func makeViewModel(_ describer: FakeDescriber, text: String) throws -> DescribeMealViewModel {
        let model = try AppModel(
            container: container, health: FakeHealth(), describer: describer,
            defaults: defaults, calendar: calendar, now: start
        )
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        let fixed = start
        let viewModel = DescribeMealViewModel(model: model, day: start, meal: .breakfast, now: { fixed })
        viewModel.text = text
        return viewModel
    }

    @Test func twoEggsAndToastAreLoggedOnlyAfterConfirming() async throws {
        let viewModel = try makeViewModel(FakeDescriber(answer: eggsAndToast), text: "Two eggs and toast ")
        #expect(!viewModel.isReadyToLog)
        await viewModel.read()

        #expect(viewModel.rows.count == 2)
        #expect(viewModel.rows[0].draft?.grams == 100)
        #expect(viewModel.rows[1].draft?.food.name.hasPrefix("Bread") == true)
        #expect(viewModel.isReadyToLog)
        #expect(viewModel.model.foodEntries(on: start).isEmpty)

        let total = viewModel.totalCalories
        #expect(viewModel.log())
        #expect(viewModel.lastLoggedEntries.count == 2)
        let entries = viewModel.model.foodEntries(on: start)
        #expect(entries.count == 2)
        #expect(entries.allSatisfy { $0.meal == .breakfast })
        #expect(abs(viewModel.model.foodTotals(on: start).kcal - total) < 0.001)
        // A second tap has nothing left to log.
        #expect(!viewModel.log())
        #expect(viewModel.model.foodEntries(on: start).count == 2)
    }

    @Test func rowsCanBeChangedReplacedAndRemoved() async throws {
        let items = eggsAndToast + [DescribedItem(food: "zzzz", quantity: 200, unit: "g")]
        let viewModel = try makeViewModel(FakeDescriber(answer: items), text: "two eggs, toast and 200 g zzzz")
        await viewModel.read()
        #expect(viewModel.rows.count == 3)
        #expect(viewModel.rows[2].draft == nil)
        #expect(viewModel.foodCount == 2)

        let banana = try #require(viewModel.model.searchFoods("banana").first)
        viewModel.replace(viewModel.rows[2].id, with: banana)
        #expect(viewModel.rows[2].draft?.grams == 200)
        viewModel.remove(viewModel.rows[1].id)

        var eggs = try #require(viewModel.rows[0].draft)
        eggs.quantityText = "0"
        viewModel.setDraft(eggs, for: viewModel.rows[0].id)
        #expect(!viewModel.log())
        #expect(viewModel.errorMessage?.hasPrefix("Egg") == true)
        #expect(viewModel.model.foodEntries(on: start).isEmpty)

        eggs.quantityText = "3"
        viewModel.setDraft(eggs, for: viewModel.rows[0].id)
        #expect(viewModel.log())
        #expect(viewModel.model.foodEntries(on: start).compactMap { $0.amount?.grams } == [150, 200])
    }

    @Test func failuresPointToSearch() async throws {
        let refused = try makeViewModel(FakeDescriber(answer: nil), text: "two eggs")
        await refused.read()
        #expect(refused.errorMessage == "Couldn't read that. Try search instead.")
        #expect(refused.rows.isEmpty && !refused.isReading && refused.canRead)

        // Foods that aren't in the text were made up.
        let invented = try makeViewModel(FakeDescriber(answer: eggsAndToast), text: "I went for a run")
        await invented.read()
        #expect(invented.rows.isEmpty)
        #expect(invented.errorMessage != nil)
    }

    @Test func changedTextIsReadAgainBeforeLogging() async throws {
        let viewModel = try makeViewModel(FakeDescriber(answer: eggsAndToast), text: "two eggs and toast")
        await viewModel.read()
        viewModel.text = "two eggs and toast and a banana"
        #expect(!viewModel.isReadyToLog)
        #expect(!viewModel.log())
    }

    @Test func availabilityFollowsTheModel() throws {
        #expect(try makeViewModel(FakeDescriber(), text: "").model.canDescribeMeals)
        #expect(try !makeViewModel(FakeDescriber(isAvailable: false), text: "").model.canDescribeMeals)
    }
}
