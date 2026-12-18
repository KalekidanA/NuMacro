// Tests/BrandedAppTests.swift — branded foods in search and barcode lookups, and source words on food rows.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct BrandedAppTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        self.calendar = calendar
    }

    private func makeModel(lookup: FakeBarcodeLookup = FakeBarcodeLookup()) throws -> AppModel {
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

    private func bundledFood(_ index: Int) -> Food {
        Food(
            id: "usda:\(index)", name: "Oat bundled \(index)",
            per100g: Nutrients(kcal: 300, protein: 10, carbs: 50, fat: 10),
            portions: [FoodPortion(label: "serving", grams: 50)], source: .verified
        )
    }

    private func brandedRow(_ index: Int) -> BrandedRow {
        BrandedRow(
            barcode: String(format: "%013d", index + 1), name: "Oat branded \(index)", brand: "Brand \(index)",
            per100g: Nutrients(kcal: 250, protein: 8, carbs: 40, fat: 8),
            servingGrams: 30, servingLabel: "1 cup"
        )
    }

    // MARK: Search

    @Test func searchOrderIsOwnThenBundledThenBrandedWithinLimits() throws {
        let model = try makeModel()
        model.bundledSearch = FoodSearch(foods: (0..<35).map(bundledFood))
        model.brandedSearch = BrandedSearch(rows: (0..<20).map(brandedRow))
        let own = Food(
            id: "custom:oat", name: "Oat saved",
            per100g: Nutrients(kcal: 300, protein: 10, carbs: 50, fat: 10),
            portions: [FoodPortion(label: "serving", grams: 100)]
        )
        try model.saveFood(own, now: start)

        let results = model.searchFoods("oat")
        #expect(results.first == own)
        #expect(results.count == 46) // 1 own + 30 bundled + 15 branded
        let bundled = results.enumerated().filter { $0.element.id.hasPrefix("usda:") }.map { $0.offset }
        let branded = results.enumerated().filter { $0.element.id.hasPrefix("barcode:") }.map { $0.offset }
        #expect(bundled.count == 30)
        #expect(branded.count == 15)
        let lastBundled = try #require(bundled.last)
        let firstBranded = try #require(branded.first)
        #expect(lastBundled < firstBranded)
    }

    @Test func savedFoodWinsOverBrandedWithTheSameBarcode() throws {
        let model = try makeModel()
        let row = BrandedRow(
            barcode: "0000000000001", name: "Oat branded", brand: "Brand",
            per100g: Nutrients(kcal: 250, protein: 8, carbs: 40, fat: 8),
            servingGrams: 30, servingLabel: "1 cup"
        )
        model.bundledSearch = FoodSearch(foods: [])
        model.brandedSearch = BrandedSearch(rows: [row])
        let saved = Food(
            id: "barcode:0000000000001", name: "Oat saved",
            per100g: Nutrients(kcal: 250, protein: 8, carbs: 40, fat: 8),
            portions: [FoodPortion(label: "serving", grams: 30)], source: .yours
        )
        try model.saveFood(saved, now: start)

        #expect(model.searchFoods("oat") == [saved])
    }

    // MARK: Barcodes

    @Test func brandedBarcodeAnswersWithNoNetworkAndSavesWhenLogged() async throws {
        let lookup = FakeBarcodeLookup()
        let model = try makeModel(lookup: lookup)
        let rows = try BrandedCatalog.load()
        let row = try #require(rows.first {
            $0.barcode.hasPrefix("0") && Barcode.normalized($0.barcode) != nil
        })
        let code = try #require(Barcode.normalized(row.barcode))
        model.bundledSearch = FoodSearch(foods: [])
        model.brandedSearch = BrandedSearch(rows: rows)

        let result = try await model.food(barcode: code)
        guard case .found(let food) = result else {
            Issue.record("Expected the branded food for \(code)")
            return
        }
        #expect(food.id == "barcode:\(code)")
        #expect(food.displaySource == .verified)
        #expect(model.savedFoods.isEmpty)
        let codes = await lookup.receivedCodes
        #expect(codes.isEmpty)

        // A 12-digit UPC-A without its leading zero still answers offline.
        let shorter = String(code.dropFirst())
        #expect(try await model.food(barcode: shorter) == .found(food))
        let codesAfterShorter = await lookup.receivedCodes
        #expect(codesAfterShorter.isEmpty)

        // Logging it saves it like a scanned food.
        try model.logFood(food, amount: food.defaultAmount, meal: .breakfast, on: start, now: start)
        #expect(model.savedFoods.map(\.food) == [food])
        #expect(model.foodEntries(on: start).map(\.food) == [food])
    }

    @Test func loadFoodsSearchesBrandedFoodsWithUSDASource() async throws {
        let model = try makeModel()
        await model.loadFoods()
        #expect(model.foodsAreReady)

        let cheerios = model.searchFoods("cheerios")
        let branded = try #require(cheerios.first { $0.id.hasPrefix("barcode:") })
        #expect(branded.displaySource == .verified)
        #expect(branded.brand != nil)

        let chobani = model.searchFoods("chobani")
        #expect(chobani.contains { $0.id.hasPrefix("barcode:") && $0.displaySource == .verified })
    }

    // MARK: Source words

    @Test func sourceWordsForEveryCase() {
        #expect(FoodText.sourceLabel(.verified) == "USDA")
        #expect(FoodText.sourceLabel(.community(confirmations: 1)) == "Open Food Facts")
        #expect(FoodText.sourceLabel(.community(confirmations: 4)) == "Community, 4 people confirmed")
        #expect(FoodText.sourceLabel(.yours) == "Yours")

        #expect(FoodText.brandAndSource(brand: "Chobani", source: .verified) == "Chobani · USDA")
        #expect(FoodText.brandAndSource(brand: nil, source: .yours) == "Yours")
        #expect(FoodText.brandAndSource(brand: "", source: .community(confirmations: 1)) == "Open Food Facts")

        #expect(FoodText.sourceDetail(.verified) == "From the USDA FoodData Central database")
        #expect(
            FoodText.sourceDetail(.community(confirmations: 1))
                == "From Open Food Facts, written by its users. Check the label"
        )
        #expect(
            FoodText.sourceDetail(.community(confirmations: 4))
                == "Added by NuMacro users, 4 confirmed. Check the label"
        )
        #expect(FoodText.sourceDetail(.yours) == "Your food")

        // Old saved foods without a source still show the right words.
        let oldUSDA = Food(
            id: "usda:1", name: "Egg", per100g: .zero,
            portions: [FoodPortion(label: "100 g", grams: 100)]
        )
        let oldBarcode = Food(
            id: "barcode:0012000161155", name: "Milk", per100g: .zero,
            portions: [FoodPortion(label: "100 g", grams: 100)]
        )
        let custom = Food(
            id: "custom:shake", name: "Shake", per100g: .zero,
            portions: [FoodPortion(label: "100 g", grams: 100)]
        )
        #expect(oldUSDA.displaySource == .verified)
        #expect(oldBarcode.displaySource == .community(confirmations: 1))
        #expect(custom.displaySource == .yours)
    }

    @Test func sourceWordsStayCalm() {
        let sources: [FoodSource] = [
            .verified, .community(confirmations: 1), .community(confirmations: 4), .yours
        ]
        var words: [String] = []
        for source in sources {
            words.append(FoodText.sourceLabel(source))
            words.append(FoodText.sourceDetail(source))
            words.append(FoodText.brandAndSource(brand: "Brand", source: source))
            words.append(FoodText.brandAndSource(brand: nil, source: source))
        }
        let banned = ["—", "error", "invalid", "failed", "unsafe", "warning"]
        for word in words {
            let lower = word.lowercased()
            for term in banned {
                #expect(!lower.contains(term), "\(word) must not contain \(term)")
            }
        }
    }
}
