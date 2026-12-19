// Tests/FoodModelTests.swift — saving the food log, recents, favorites and custom foods.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct FoodModelTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC

    private let egg = Food(
        id: "usda:1", name: "Egg, boiled", per100g: Nutrients(kcal: 143, protein: 12, carbs: 1, fat: 10),
        portions: [FoodPortion(label: "large", grams: 50)], isCommon: true
    )
    private let shake = Food(
        id: "custom:shake", name: "Morning shake", per100g: Nutrients(kcal: 100, protein: 10, carbs: 8, fat: 2),
        portions: [FoodPortion(label: "serving", grams: 300)]
    )

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        calendar = Self.calendar(secondsFromGMT: 0)
    }

    private static func calendar(secondsFromGMT seconds: Int) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: seconds) ?? .gmt
        return calendar
    }

    private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

    private func relaunch(calendar: Calendar? = nil, now: Date? = nil) throws -> AppModel {
        try AppModel(
            container: container, health: FakeHealth(), defaults: defaults,
            calendar: calendar ?? self.calendar, now: now ?? start
        )
    }

    private var profile: UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: start
        )
    }

    private func makeModel() throws -> AppModel {
        let model = try relaunch()
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        return model
    }

    private func eggs(_ quantity: Double) -> FoodAmount {
        FoodAmount(quantity: quantity, portion: FoodPortion(label: "large", grams: 50))
    }

    // MARK: The log

    @Test func entrySurvivesRelaunchAndTotalsAddUp() throws {
        let model = try makeModel()
        let targets = try #require(model.targets(on: start))
        #expect(model.caloriesLeft(on: start, now: start) == targets.calories)

        try model.logFood(egg, amount: eggs(2), meal: .breakfast, on: start, now: start)
        let lunch = Nutrients(kcal: 500, protein: 30, carbs: 50, fat: 20)
        try model.quickAdd(name: "Lunch", nutrients: lunch, meal: .lunch, on: start, now: start)

        let reopened = try relaunch()
        let entries = reopened.foodEntries(on: start)
        #expect(entries == model.foodEntries(on: start))
        #expect(entries.map(\.name) == ["Egg, boiled", "Lunch"])
        #expect(entries.first?.target == DayTarget(calories: targets.calories, proteinGrams: targets.proteinGrams))
        #expect(reopened.foodTotals(on: start).kcal == 643)
        #expect(reopened.foodTotals(on: start).protein == 42)
        #expect(reopened.caloriesLeft(on: start, now: start) == targets.calories - 643)
        #expect(reopened.proteinLeft(on: start, now: start) == targets.proteinGrams - 42)
        #expect(reopened.foodEntries(on: day(1)).isEmpty)
    }

    @Test func goingOverIsNegative() throws {
        let model = try makeModel()
        let target = try #require(model.targets(on: start)).calories
        let feast = Nutrients(kcal: Double(target) + 120, protein: 0, carbs: 0, fat: 0)
        try model.quickAdd(name: "Feast", nutrients: feast, meal: .dinner, on: start, now: start)
        #expect(model.caloriesLeft(on: start, now: start) == -120)
    }

    @Test func nothingIsLoggedBeforeOnboarding() throws {
        let model = try relaunch()
        try model.logFood(egg, amount: eggs(1), meal: .snack, on: start, now: start)
        #expect(model.foodEntries(on: start).isEmpty)
        #expect(model.caloriesLeft(on: start, now: start) == nil)
    }

    @Test func loggedNumbersStayWhenTheFoodChanges() throws {
        let model = try makeModel()
        try model.saveFood(shake, now: start)
        try model.logFood(shake, amount: shake.defaultAmount, meal: .breakfast, on: start, now: start)
        var corrected = shake
        corrected.per100g.kcal = 200
        try model.saveFood(corrected, now: day(1))

        let reopened = try relaunch()
        #expect(reopened.foodTotals(on: start).kcal == 300)
        #expect(reopened.foodEntries(on: start).first?.food == shake)
        // Logging it again uses the corrected food.
        #expect(reopened.recentFoods(on: start).first?.food == corrected)
    }

    @Test func loggingReturnsTheEntryAndBarcodeQuickAddSavesAFood() async throws {
        let model = try makeModel()
        let entry = try #require(try model.logFood(egg, amount: eggs(1), meal: .breakfast, on: start, now: start))
        #expect(model.foodEntries(on: start) == [entry])

        let nutrients = Nutrients(kcal: 200, protein: 5, carbs: 30, fat: 8)
        let quick = try #require(
            try model.quickAdd(name: "Mystery bar", nutrients: nutrients, meal: .snack, on: start, now: start)
        )
        #expect(quick.name == "Mystery bar")
        #expect(model.foodEntries(on: start).count == 2)

        // An unknown barcode's quick add is saved as the user's own food for the next scan.
        let barcode = "0123456789012"
        let saved = try model.saveQuickAddFood(barcode: barcode, name: "Mystery bar", nutrients: nutrients, now: start)
        #expect(saved.id == "barcode:\(barcode)")
        #expect(saved.displaySource == .yours)
        #expect(abs(saved.nutrients(for: saved.defaultAmount).kcal - 200) < 0.0001)
        #expect(try await model.food(barcode: barcode) == .found(saved))
        #expect(try await model.food(barcode: "0123456789012") == .found(saved))
    }

    @Test func lateEntryStaysOnItsDayAfterTravel() throws {
        let model = try makeModel()
        let late = start.addingTimeInterval(11.5 * 3_600) // 23:30 on January 1
        try model.logFood(egg, amount: eggs(1), meal: .snack, on: late, now: late)

        // Two hours east it is already January 2 at that moment.
        let abroad = try relaunch(calendar: Self.calendar(secondsFromGMT: 2 * 3_600))
        let entry = try #require(abroad.foodEntries(on: start).first)
        #expect(abroad.foodEntries(on: day(1)).isEmpty)

        // Undo puts it back on the same day too.
        try abroad.deleteEntry(entry)
        try abroad.restoreEntry(entry)
        #expect(abroad.foodEntries(on: start) == [entry])
        #expect(abroad.foodEntries(on: day(1)).isEmpty)
    }

    @Test func editingTheAmountRescales() throws {
        let model = try makeModel()
        try model.logFood(egg, amount: eggs(2), meal: .breakfast, on: start, now: start)
        let entry = try #require(model.foodEntries(on: start).first)
        try model.updateEntry(entry, amount: eggs(4), meal: .lunch)

        let edited = try #require(try relaunch().foodEntries(on: start).first)
        #expect(edited.id == entry.id)
        #expect(edited.nutrients.kcal == 286)
        #expect(edited.amount == eggs(4))
        #expect(edited.meal == .lunch)
    }

    @Test func editingAQuickAdd() throws {
        let model = try makeModel()
        let first = Nutrients(kcal: 300, protein: 10, carbs: 0, fat: 0)
        try model.quickAdd(name: "Quick add", nutrients: first, meal: .snack, on: start, now: start)
        let entry = try #require(model.foodEntries(on: start).first)
        try model.updateEntry(entry, amount: eggs(1), meal: .lunch)
        #expect(model.foodEntries(on: start).first?.nutrients == first)
        #expect(model.foodEntries(on: start).first?.meal == .lunch)

        let second = Nutrients(kcal: 350, protein: 12, carbs: 0, fat: 0)
        try model.updateQuickAdd(entry, name: "Soup", nutrients: second, meal: .dinner)
        let edited = try #require(try relaunch().foodEntries(on: start).first)
        #expect(edited.name == "Soup")
        #expect(edited.nutrients == second)
        #expect(edited.meal == .dinner)
    }

    @Test func deleteThenRestoreGivesTheSameEntry() throws {
        let model = try makeModel()
        try model.logFood(egg, amount: eggs(2), meal: .breakfast, on: start, now: start)
        let entry = try #require(model.foodEntries(on: start).first)
        try model.deleteEntry(entry)
        #expect(model.foodEntries(on: start).isEmpty)
        #expect(try relaunch().foodEntries(on: start).isEmpty)
        try model.restoreEntry(entry)
        try model.restoreEntry(entry)
        #expect(model.foodEntries(on: start) == [entry])
        #expect(try relaunch().foodEntries(on: start) == [entry])
    }

    @Test func pastDaysKeepTheirTarget() throws {
        let model = try makeModel()
        try model.logFood(egg, amount: eggs(1), meal: .lunch, on: start, now: start)
        let old = try #require(model.foodEntries(on: start).first?.target)

        var edited = try #require(model.profile)
        edited.goal = edited.goal == .maintain ? .buildMuscle : .maintain
        try model.updateProfile(edited, now: day(1))
        #expect(model.targets(on: day(1))?.calories != old.calories)
        // A goal change keeps the log, and a forgotten snack added later uses that day's target.
        try model.logFood(egg, amount: eggs(1), meal: .snack, on: start, now: day(1))
        #expect(model.foodEntries(on: start).map(\.target) == [old, old])
        #expect(model.caloriesLeft(on: start, now: day(1)) == old.calories - 143)
    }

    @Test func daysOlderThanSixtyDaysStillOpenAndEdit() throws {
        try makeModel().logFood(egg, amount: eggs(2), meal: .lunch, on: start, now: start)
        let later = try relaunch(now: day(60))
        #expect(later.foodLog.isEmpty)
        #expect(later.recentFoods(on: day(60)).isEmpty)
        let entry = try #require(later.foodEntries(on: start).first)
        try later.updateEntry(entry, amount: eggs(1), meal: .lunch)
        #expect(later.foodTotals(on: start).kcal == 71.5)

        // The 60th day back is still a recent one.
        #expect(try relaunch(now: day(59)).recentFoods(on: day(59)).count == 1)
    }

    // MARK: Recents, favorites and search

    @Test func recentsShowEachFoodOnceWithTheLastAmount() throws {
        let model = try makeModel()
        try model.logFood(egg, amount: eggs(1), meal: .breakfast, on: start, now: start)
        try model.logFood(shake, amount: shake.defaultAmount, meal: .snack, on: day(1), now: day(1))
        try model.logFood(egg, amount: eggs(2), meal: .lunch, on: day(2), now: day(2))
        // Logged at the very same time: the later one wins.
        try model.logFood(egg, amount: eggs(3), meal: .lunch, on: day(2), now: day(2))
        try model.quickAdd(name: "Quick add", nutrients: .zero, meal: .snack, on: day(2), now: day(2))

        let expected = [
            RecentFood(food: egg, amount: eggs(3)), RecentFood(food: shake, amount: shake.defaultAmount)
        ]
        #expect(model.recentFoods(on: day(2)) == expected)
        #expect(try relaunch(now: day(2)).recentFoods(on: day(2)) == expected)
    }

    @Test func favoritesSurviveRelaunch() throws {
        let model = try makeModel()
        try model.saveFood(shake, now: start)
        try model.setFavorite(shake, true, now: start)
        try model.setFavorite(egg, true, now: start)
        // A new version of a food stays a favorite.
        try model.saveFood(shake, now: day(1))

        let reopened = try relaunch()
        #expect(reopened.favoriteFoods == [egg, shake])
        #expect(reopened.isFavorite(egg))
        try reopened.setFavorite(egg, false)
        try reopened.setFavorite(shake, false)
        #expect(try relaunch().favoriteFoods.isEmpty)
        // A custom food is still there, a bundled one doesn't need to be.
        #expect(try relaunch().savedFoods.map(\.food) == [shake])
    }

    @Test func searchFindsBundledAndOwnFoods() async throws {
        let model = try makeModel()
        #expect(!model.foodsAreReady)
        async let first: Void = model.loadFoods()
        async let second: Void = model.loadFoods()
        _ = await (first, second)
        #expect(model.foodsAreReady)
        let bundled = model.searchFoods("egg")
        #expect(bundled.first?.isCommon == true)
        #expect(bundled.filter { $0.id.hasPrefix("usda:") }.count == 30)
        #expect(bundled.count <= 50)

        // A favorite bundled food isn't listed twice.
        try model.setFavorite(try #require(bundled.first), true)
        #expect(model.searchFoods("egg") == bundled)

        try model.saveFood(shake)
        #expect(model.searchFoods("morning shake").first == shake)
        #expect(model.searchFoods("shake").count <= 50)
    }

    // MARK: Deleting and older databases

    @Test func deleteAllDataClearsFood() async throws {
        let model = try makeModel()
        try model.logFood(egg, amount: eggs(1), meal: .lunch, on: start, now: start)
        try model.saveFood(shake)
        try model.setFavorite(egg, true)
        try await model.deleteAllData()
        for current in [model, try relaunch()] {
            #expect(current.foodEntries(on: start).isEmpty)
            #expect(current.recentFoods(on: start).isEmpty)
            #expect(current.favoriteFoods.isEmpty)
            #expect(current.savedFoods.isEmpty)
        }
    }

    @Test func databaseFromBeforeFoodStillOpens() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "food-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func open(_ models: [any PersistentModel.Type]) throws -> ModelContainer {
            let schema = Schema(models)
            let url = folder.appending(path: "app.store")
            return try ModelContainer(
                for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            )
        }

        do {
            let old = try open([
                ProfileRecord.self, WeightRecord.self, AdjustmentRecord.self, WorkoutRecord.self, SwapRecord.self
            ])
            old.mainContext.insert(try ProfileRecord(profile, termsVersion: "1.0", now: start))
            old.mainContext.insert(WeightRecord(WeightSample(date: start, kg: 79)))
            try old.mainContext.save()
        }

        let model = try AppModel(
            container: open(AppSchema.models), health: FakeHealth(), defaults: defaults, calendar: calendar, now: start
        )
        #expect(model.profile == profile)
        #expect(model.samples.map(\.kg) == [79])
        try model.logFood(egg, amount: eggs(1), meal: .lunch, on: start, now: start)
        #expect(model.foodEntries(on: start).count == 1)
    }
}
