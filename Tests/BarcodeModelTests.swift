// Tests/BarcodeModelTests.swift — barcode lookups through AppModel: saved foods first, then the lookup once.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

actor FakeBarcodeLookup: BarcodeLookup {
    enum Failure: Error, Equatable {
        case offline
    }

    enum Outcome: Sendable {
        case data(Data)
        case fail
    }

    private var outcomes: [Outcome] = []
    private(set) var receivedCodes: [String] = []

    func enqueue(_ outcome: Outcome) {
        outcomes.append(outcome)
    }

    func product(code: String) async throws -> Data {
        receivedCodes.append(code)
        guard !outcomes.isEmpty else { throw Failure.offline }
        switch outcomes.removeFirst() {
        case .data(let data):
            return data
        case .fail:
            throw Failure.offline
        }
    }
}

@MainActor
struct BarcodeModelTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private let completeJSON = Data("""
    {"status": 1, "product": {
      "product_name": "Whole milk",
      "brands": "Dairy Co",
      "serving_quantity": 250,
      "serving_quantity_unit": "ml",
      "nutriments": {
        "energy-kcal_100g": 64, "proteins_100g": 3.3, "carbohydrates_100g": 4.8, "fat_100g": 3.6
      },
      "allergens_tags": ["en:milk"]
    }}
    """.utf8)

    private let incompleteJSON = Data("""
    {"status": 1, "product": {
      "product_name": "Cereal bar",
      "nutriments": {"energy-kcal_100g": 420, "carbohydrates_100g": 60, "fat_100g": 12}
    }}
    """.utf8)

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        calendar = Calendar(identifier: .gregorian)
    }

    private func makeModel(lookup: FakeBarcodeLookup) throws -> AppModel {
        let model = try AppModel(
            container: container, health: FakeHealth(), lookup: lookup,
            defaults: defaults, calendar: calendar, now: start
        )
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        return model
    }

    @Test func foundFoodIsSavedAndAnsweredLocallyNextTime() async throws {
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(completeJSON))
        let model = try makeModel(lookup: lookup)

        let first = try await model.food(barcode: "012000161155")
        guard case .found(let food) = first else {
            Issue.record("Expected a found food")
            return
        }
        #expect(food.id == "barcode:0012000161155")
        #expect(food.name == "Whole milk")
        #expect(food.brand == "Dairy Co")
        #expect(food.allergens == [.dairy])
        #expect(model.savedFoods.map(\.food) == [food])
        let firstCodes = await lookup.receivedCodes
        #expect(firstCodes == ["0012000161155"])

        // A second scan uses the saved food and never calls the lookup again, also after a relaunch.
        let second = try await model.food(barcode: "0012000161155")
        #expect(second == .found(food))
        let reopened = try AppModel(
            container: container, health: FakeHealth(), lookup: lookup,
            defaults: defaults, calendar: calendar, now: start
        )
        let third = try await reopened.food(barcode: "012000161155")
        #expect(third == .found(food))
        let codesAfter = await lookup.receivedCodes
        #expect(codesAfter == ["0012000161155"])
    }

    @Test func incompleteProductReturnsDraftAndIsNotSaved() async throws {
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(incompleteJSON))
        let model = try makeModel(lookup: lookup)

        let result = try await model.food(barcode: "012000161155")
        guard case .incomplete(let draft) = result else {
            Issue.record("Expected an incomplete draft")
            return
        }
        #expect(draft.id == "barcode:0012000161155")
        #expect(draft.name == "Cereal bar")
        #expect(draft.caloriesPer100g == 420)
        #expect(draft.proteinPer100g == nil)
        #expect(model.savedFoods.isEmpty)
    }

    @Test func notFoundDoesNotSaveAnything() async throws {
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.data(Data(#"{"status": 0, "code": "0012000161155"}"#.utf8)))
        let model = try makeModel(lookup: lookup)

        #expect(try await model.food(barcode: "012000161155") == .notFound)
        #expect(model.savedFoods.isEmpty)
        let codes = await lookup.receivedCodes
        #expect(codes == ["0012000161155"])
    }

    @Test func wrongCheckDigitIsRefusedWithoutTheNetwork() async throws {
        let lookup = FakeBarcodeLookup()
        let model = try makeModel(lookup: lookup)

        #expect(try await model.food(barcode: "012000161154") == .notFound)
        #expect(try await model.food(barcode: "not a code") == .notFound)
        let codes = await lookup.receivedCodes
        #expect(codes.isEmpty)
    }

    @Test func networkErrorIsPassedOn() async throws {
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.fail)
        let model = try makeModel(lookup: lookup)

        do {
            _ = try await model.food(barcode: "012000161155")
            Issue.record("Expected the lookup error to be passed on")
        } catch {
            #expect(error as? FakeBarcodeLookup.Failure == .offline)
        }
    }
}
