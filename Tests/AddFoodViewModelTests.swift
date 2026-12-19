// Tests/AddFoodViewModelTests.swift — food search as you type, portions and calories, recents and custom foods.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct AddFoodViewModelTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private let egg = Food(
        id: "custom:egg", name: "Egg, boiled", per100g: Nutrients(kcal: 143, protein: 12, carbs: 1, fat: 10),
        portions: [FoodPortion(label: "large", grams: 50)]
    )
    private let shake = Food(
        id: "custom:shake", name: "Morning shake", per100g: Nutrients(kcal: 100, protein: 10, carbs: 8, fat: 2),
        portions: [FoodPortion(label: "serving", grams: 300)]
    )

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        calendar = utc
    }

    private var profile: UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: start
        )
    }

    private func makeModel() throws -> AppModel {
        let model = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar, now: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        return model
    }

    private func eggs(_ quantity: Double) -> FoodAmount {
        FoodAmount(quantity: quantity, portion: FoodPortion(label: "large", grams: 50))
    }

    // MARK: Search

    @Test func searchResultsFollowTypedText() async throws {
        let model = try makeModel()
        await model.loadFoods()
        let fixed = start
        let vw = AddFoodViewModel(model: model, day: start, meal: .breakfast, now: { fixed }, searchDelay: .zero)

        #expect(vw.results.isEmpty)
        vw.query = "   "
        await vw.awaitSearch()
        #expect(vw.results.isEmpty)

        vw.query = "egg"
        await vw.awaitSearch()
        let eggs = vw.results
        #expect(eggs.first?.isCommon == true)
        #expect(eggs.contains { $0.name.localizedCaseInsensitiveContains("egg") })

        vw.query = "banana"
        await vw.awaitSearch()
        let bananas = vw.results
        #expect(!bananas.isEmpty)
        #expect(bananas.first?.id != eggs.first?.id)

        // The user's own foods come first.
        try model.saveFood(shake, now: start)
        vw.reloadListsIfNeeded()
        vw.query = "morning shake"
        await vw.awaitSearch()
        #expect(vw.results.first == shake)

        vw.query = "zzzzzzzz"
        await vw.awaitSearch()
        #expect(vw.results.isEmpty)
    }

    // MARK: Portions and quantities

    @Test func changingPortionAndQuantityGivesRightCalories() throws {
        var draft = PortionDraft(food: egg)
        #expect(draft.portion.label == "large")
        #expect(draft.quantity == 1)
        #expect(abs(draft.nutrients.kcal - 71.5) < 0.0001)

        draft.quantityText = "2"
        #expect(draft.grams == 100)
        #expect(abs(draft.nutrients.kcal - 143) < 0.0001)
        #expect(abs(draft.nutrients.protein - 12) < 0.0001)
        #expect(abs(draft.nutrients.carbs - 1) < 0.0001)
        #expect(abs(draft.nutrients.fat - 10) < 0.0001)

        // The same amount written in grams.
        let gramIndex = try #require(draft.choices.firstIndex { $0.label == "g" })
        draft.portionIndex = gramIndex
        draft.quantityText = "150"
        #expect(draft.grams == 150)
        #expect(abs(draft.nutrients.kcal - 214.5) < 0.0001)

        // Steps of 10 for grams.
        draft.adjust(by: 1)
        #expect(draft.quantity == 160)
        draft.adjust(by: -1)
        #expect(draft.quantity == 150)

        // Steps of 0.5 for portions.
        draft.portionIndex = 0
        draft.quantityText = "1"
        draft.adjust(by: 1)
        #expect(draft.quantity == 1.5)
        #expect(draft.amount?.grams == 75)
        #expect(abs(draft.nutrients.kcal - 107.25) < 0.0001)
    }

    @Test func quantityLimitsAreChecked() throws {
        var draft = PortionDraft(food: egg)

        draft.quantityText = "0"
        #expect(draft.problem == "Enter an amount over 0.")
        #expect(draft.amount == nil)
        #expect(draft.nutrients == .zero)

        draft.quantityText = "-1"
        #expect(draft.problem == "Enter an amount over 0.")

        draft.quantityText = "abc"
        #expect(draft.problem == "Enter an amount over 0.")

        // 101 large eggs is 5,050 g.
        draft.quantityText = "101"
        #expect(draft.problem == "Enter an amount up to 5,000 g.")
        #expect(draft.amount == nil)

        draft.quantityText = "100"
        #expect(draft.problem == nil)
        #expect(draft.amount?.grams == 5_000)

        let gramIndex = try #require(draft.choices.firstIndex { $0.label == "g" })
        draft.portionIndex = gramIndex
        draft.quantityText = "5000"
        #expect(draft.problem == nil)
        draft.quantityText = "5001"
        #expect(draft.problem == "Enter an amount up to 5,000 g.")

        // Adjusting never goes below zero.
        draft.quantityText = "0"
        draft.adjust(by: -1)
        #expect(draft.quantity == 0)
    }

    /// "1,000" would be read back as 1, so editing a big amount would shrink it.
    @Test func bigNumbersSurviveEditing() throws {
        let grams = FoodAmount(quantity: 1_250, portion: FoodPortion(label: "g", grams: 1))
        #expect(PortionDraft(food: egg, amount: grams).amount == grams)

        var draft = PortionDraft(food: egg, amount: FoodAmount(quantity: 990, portion: grams.portion))
        draft.adjust(by: 1)
        draft.adjust(by: 1)
        #expect(draft.quantity == 1_010)

        let model = try makeModel()
        let feast = Nutrients(kcal: 1_250, protein: 60, carbs: 120.5, fat: 50)
        try model.quickAdd(name: "Feast", nutrients: feast, meal: .dinner, on: start, now: start)
        let entry = try #require(model.foodEntries(on: start).first)
        #expect(QuickAddDraft(editing: entry).nutrients == feast)
    }

    @Test func eatMovesToTheNewDayUnlessAPastDayWasPicked() {
        let monday = calendar.startOfDay(for: start)
        let tuesday = monday.addingTimeInterval(86_400)
        let sunday = monday.addingTimeInterval(-86_400)
        #expect(FoodLogTime.dayToShow(selected: monday, lastToday: monday, today: tuesday) == tuesday)
        #expect(FoodLogTime.dayToShow(selected: sunday, lastToday: monday, today: tuesday) == sunday)
    }

    // MARK: Recents and favorites

    @Test func recentFoodStartsWithLastAmount() throws {
        let model = try makeModel()
        try model.logFood(egg, amount: eggs(2), meal: .breakfast, on: start, now: start)
        let fixed = start
        let vw = AddFoodViewModel(model: model, day: start, meal: .lunch, now: { fixed })

        let recent = try #require(vw.recents.first)
        #expect(recent.food == egg)
        #expect(recent.amount == eggs(2))

        let fromRecent = PortionDraft(food: recent.food, amount: recent.amount)
        #expect(fromRecent.quantity == 2)
        #expect(fromRecent.portion.label == "large")
        #expect(abs(fromRecent.nutrients.kcal - 143) < 0.0001)

        let fresh = PortionDraft(food: egg)
        #expect(fresh.quantity == 1)
        #expect(fresh.portion.label == "large")
        #expect(abs(fresh.nutrients.kcal - 71.5) < 0.0001)
    }

    @Test func favoritesComeFromSavedFoods() throws {
        let model = try makeModel()
        try model.saveFood(shake, now: start)
        try model.setFavorite(shake, true, now: start)
        let fixed = start
        let vw = AddFoodViewModel(model: model, day: start, meal: .lunch, now: { fixed })
        #expect(vw.favorites == [shake])
    }

    // MARK: One-tap logging

    @Test func oneTapLogsOnce() throws {
        let model = try makeModel()
        let fixed = start
        let vw = AddFoodViewModel(model: model, day: start, meal: .lunch, now: { fixed })
        let amount = eggs(2)

        #expect(vw.quickLog(egg, amount: amount))
        let entries = model.foodEntries(on: start)
        #expect(entries.count == 1)
        let entry = try #require(entries.first)
        #expect(entry.name == "Egg, boiled")
        #expect(entry.food == egg)
        #expect(entry.amount == amount)
        #expect(entry.meal == .lunch)
        #expect(entry.nutrients == egg.nutrients(for: amount))
        #expect(vw.loggedFoodID == egg.id)
        #expect(vw.loggedEntry == entry)
        #expect(vw.errorMessage == nil)
    }

    @Test func oneTapLogGuardsRepeatAndUndoRemovesIt() throws {
        let model = try makeModel()
        let fixed = start
        let vw = AddFoodViewModel(model: model, day: start, meal: .lunch, now: { fixed })

        #expect(vw.quickLog(egg, amount: eggs(1)))
        // The same row doesn't log twice while it shows Logged.
        #expect(!vw.quickLog(egg, amount: eggs(1)))
        #expect(model.foodEntries(on: start).count == 1)

        vw.clearLoggedUndo()
        #expect(vw.loggedEntry == nil)
        #expect(model.foodEntries(on: start).count == 1)
        #expect(!vw.undoLastLog())

        #expect(vw.quickLog(shake, amount: shake.defaultAmount))
        #expect(model.foodEntries(on: start).count == 2)
        #expect(vw.undoLastLog())
        #expect(model.foodEntries(on: start).map(\.food) == [egg])
        #expect(vw.loggedFoodID == nil)
    }

    @Test func portionSheetStartsWithNaturalUnitThenGrams() throws {
        let raw = Food(
            id: "usda:bacon", name: "Bacon, raw", per100g: Nutrients(kcal: 541, protein: 37, carbs: 1, fat: 42),
            portions: [FoodPortion(label: "100 g", grams: 100), FoodPortion(label: "slice raw", grams: 28)]
        )
        let natural = PortionDraft(food: raw)
        #expect(natural.portion.label == "slice raw")
        #expect(natural.quantity == 1)

        let gramsOnly = Food(
            id: "usda:raw", name: "Pork, raw", per100g: Nutrients(kcal: 200, protein: 20, carbs: 0, fat: 13),
            portions: [FoodPortion(label: "100 g", grams: 100)]
        )
        #expect(PortionDraft(food: gramsOnly).portion.label == "100 g")

        // After logging a portion, that portion is used first next time.
        let model = try makeModel()
        #expect(model.lastLoggedAmount(for: raw, now: start) == nil)
        let slice = FoodAmount(quantity: 2, portion: FoodPortion(label: "slice raw", grams: 28))
        try model.logFood(raw, amount: slice, meal: .breakfast, on: start, now: start)
        let last = try #require(model.lastLoggedAmount(for: raw, now: start))
        #expect(last == slice)
        let draft = PortionDraft(food: raw, amount: last)
        #expect(draft.quantity == 2)
        #expect(draft.portion.label == "slice raw")
    }

    @Test func eatMidnightMovesToTheNextDay() throws {
        let noon = start
        let next = try #require(FoodLogTime.nextMidnight(after: noon, calendar: calendar))
        #expect(next == calendar.startOfDay(for: start).addingTimeInterval(86_400))
    }

    @Test func searchRanksExactStartThenLoggedThenCommonThenBranded() throws {
        let model = try makeModel()
        func food(_ id: String, _ name: String, common: Bool = false) -> Food {
            Food(
                id: id, name: name, per100g: Nutrients(kcal: 300, protein: 10, carbs: 50, fat: 10),
                portions: [FoodPortion(label: "serving", grams: 50)], isCommon: common, source: .verified
            )
        }
        let exact = food("usda:exact", "Oat")
        let logged = food("usda:logged", "Crunchy oat bar")
        let common = food("usda:common", "Oatmeal", common: true)
        let branded = BrandedRow(
            barcode: "0000000000001", name: "Crunchy oat", brand: "Brand",
            per100g: Nutrients(kcal: 250, protein: 8, carbs: 40, fat: 8), servingGrams: 30
        )
        model.bundledSearch = FoodSearch(foods: [logged, common, exact])
        model.brandedSearch = BrandedSearch(rows: [branded])

        var expected = [exact.id, common.id, logged.id, "barcode:0000000000001"]
        #expect(model.searchFoods("oat").map(\.id) == expected)

        try model.logFood(logged, amount: logged.defaultAmount, meal: .breakfast, on: start, now: start)
        expected = [exact.id, logged.id, common.id, "barcode:0000000000001"]
        #expect(model.searchFoods("oat").map(\.id) == expected)
    }

    @Test func retryAfterAFoodLoadFailureLoadsFoodsAgain() async throws {
        let model = try makeModel()
        model.foodLoadFailed = true
        model.bundledSearch = FoodSearch(foods: [])
        model.brandedSearch = BrandedSearch(rows: [])
        await model.retryLoadFoods()
        #expect(!model.foodLoadFailed)
        #expect(model.foodsAreReady)
        #expect(model.searchFoods("egg").first?.isCommon == true)
    }

    @Test func loggingOnAPastDayUsesAMealTime() throws {
        let model = try makeModel()
        let yesterday = start.addingTimeInterval(-86_400)
        let fixed = start
        let vw = AddFoodViewModel(model: model, day: yesterday, meal: .breakfast, now: { fixed })

        #expect(vw.quickLog(egg, amount: eggs(1)))
        #expect(model.foodEntries(on: start).isEmpty)
        let entry = try #require(model.foodEntries(on: yesterday).first)
        #expect(entry.meal == .breakfast)
        #expect(model.calendar.component(.hour, from: entry.loggedAt) == 8)
    }

    // MARK: Custom foods

    @Test func customFoodSavesPer100g() throws {
        var draft = CustomFoodDraft()
        #expect(draft.problem == "Enter a name.")

        draft.name = "Rice cake"
        #expect(draft.problem == "Enter the serving size in grams, for example 30.")

        draft.servingGrams = "30"
        #expect(draft.problem == "Enter calories per serving, for example 120.")

        draft.calories = "120"
        draft.protein = "2"
        draft.carbs = "25"
        draft.fat = "1"
        #expect(draft.problem == nil)

        // 30 g with 120 kcal is 400 kcal per 100 g.
        let per100 = try #require(draft.per100g)
        #expect(abs(per100.kcal - 400) < 0.0001)
        #expect(abs(per100.protein - 2 * 100 / 30) < 0.0001)
        #expect(abs(per100.carbs - 25 * 100 / 30) < 0.0001)
        #expect(abs(per100.fat - 1 * 100 / 30) < 0.0001)

        let food = try #require(draft.makeFood(id: "custom:test"))
        #expect(food.id == "custom:test")
        #expect(food.name == "Rice cake")
        #expect(food.per100g == per100)
        #expect(food.portions == [FoodPortion(label: "serving", grams: 30)])
        #expect(abs(food.nutrients(for: food.defaultAmount).kcal - 120) < 0.0001)
        #expect(food.amountChoices.map(\.label) == ["serving", "g", "oz"])
    }

    @Test func customFoodCantHoldMoreThanItWeighs() {
        var draft = CustomFoodDraft(name: "Oil", servingGrams: "14", calories: "126", fat: "14")
        #expect(draft.problem == nil)
        draft.calories = "1260"
        #expect(draft.problem == "That's more than fits in 14 g. Check the serving size.")
        draft.calories = "120"
        draft.protein = "14"
        #expect(draft.problem == "That's more than fits in 14 g. Check the serving size.")
    }

    @Test func customFoodChecksAndBlankMacros() throws {
        var draft = CustomFoodDraft()
        draft.name = "Water"
        draft.servingGrams = "250"
        draft.calories = "0"
        #expect(draft.problem == nil)
        let water = try #require(draft.per100g)
        #expect(water.kcal == 0)
        #expect(water.protein == 0)
        #expect(water.carbs == 0)
        #expect(water.fat == 0)

        draft.name = "   "
        #expect(draft.problem == "Enter a name.")
        draft.name = "Granola"
        draft.servingGrams = "0"
        #expect(draft.problem == "Enter the serving size in grams, for example 30.")
        draft.servingGrams = "30"
        draft.calories = "5001"
        #expect(draft.problem == "Enter calories from 0 to 5,000.")
        draft.calories = "120"
        draft.protein = "501"
        #expect(draft.problem == "Enter protein from 0 to 500 g.")
        draft.protein = "2"
        draft.carbs = "x"
        #expect(draft.problem == "Enter carbs from 0 to 500 g.")
        draft.carbs = "20"
        draft.fat = "-1"
        #expect(draft.problem == "Enter fat from 0 to 500 g.")
        #expect(draft.makeFood() == nil)
    }
}
