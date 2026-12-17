// Tests/MealPlanModelTests.swift — saving the meal plan, swaps, logging planned meals and following the targets.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct MealPlanModelTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let wednesday = Date(timeIntervalSince1970: 1_768_392_000) // 2026-01-14 12:00 UTC

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = 1
        self.calendar = calendar
    }

    private var profile: UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: wednesday
        )
    }

    private func day(_ offset: Int) -> Date { wednesday.addingTimeInterval(Double(offset) * 86_400) }

    private func launch(_ container: ModelContainer? = nil) async throws -> AppModel {
        let model = try AppModel(
            container: container ?? self.container, health: FakeHealth(), defaults: defaults,
            calendar: calendar, now: wednesday
        )
        await model.loadMealPlanner()
        return model
    }

    private func makeModel() async throws -> AppModel {
        let model = try await launch()
        try model.completeOnboarding(profile, termsVersion: "1.0", now: wednesday)
        return model
    }

    private func meals(_ model: AppModel, _ offset: Int) -> [PlannedMeal] {
        model.plannedMeals(on: day(offset), now: wednesday)
    }

    private func week(_ model: AppModel) -> [[PlannedMeal]] { (-3...3).map { meals(model, $0) } }

    /// Moves the daily calories through a finished weekly check.
    private func setOffset(_ kcal: Int) throws {
        container.mainContext.insert(
            AdjustmentRecord(WeeklyAdjustment(offsetKcal: kcal, reason: .onTrack), weekIndex: 1, now: wednesday)
        )
        try container.mainContext.save()
    }

    @Test func emptyUntilReadyAndBeforeOnboarding() async throws {
        let model = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar, now: wednesday
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: wednesday)
        #expect(!model.mealPlannerIsReady)
        #expect(meals(model, 0).isEmpty)
        async let first: Void = model.loadMealPlanner()
        async let second: Void = model.loadMealPlanner()
        _ = await (first, second)
        #expect(model.mealPlannerIsReady && model.foodsAreReady)
        #expect(meals(model, 0).map(\.meal) == Meal.allCases)

        try await model.deleteAllData()
        #expect(meals(model, 0).isEmpty)
    }

    @Test func planIsTheSameAfterARelaunch() async throws {
        let model = try await makeModel()
        let first = week(model)
        #expect(first.allSatisfy { $0.count == 4 })
        #expect(try container.mainContext.fetch(FetchDescriptor<MealPlanRecord>()).map(\.weekKey) == [20_260_111])
        let planned = try #require(first[3].first)
        let recipe = try #require(model.recipe(planned.recipeID))
        #expect(recipe.items.allSatisfy { model.ingredient($0.ingredient) != nil })
        #expect(try await week(launch()) == first)
        // A past week without a plan stays empty, the next week gets its own.
        #expect(meals(model, -7).isEmpty)
        #expect(!meals(model, 7).isEmpty)
    }

    @Test func aSwapStaysAndChangesOnlyThatMeal() async throws {
        let model = try await makeModel()
        let before = week(model)
        let dinner = try #require(before[4].first { $0.meal == .dinner })
        let choice = try #require(model.mealSwaps(for: dinner, on: day(1), now: wednesday).first)
        try model.swapMeal(dinner, with: choice, on: day(1), now: wednesday)

        var expected = before
        expected[4][2] = choice
        #expect(week(model) == expected)
        #expect(try await week(launch()) == expected)
    }

    @Test func loggingAPlannedMeal() async throws {
        let model = try await makeModel()
        let lunch = try #require(meals(model, 0).first { $0.meal == .lunch })
        #expect(!model.isLogged(lunch, on: wednesday))
        try model.logPlannedMeal(lunch, on: wednesday, now: wednesday)
        try model.logPlannedMeal(lunch, on: wednesday, now: wednesday)
        let entries = model.foodEntries(on: wednesday)
        #expect(entries.count == 1)
        let entry = try #require(entries.first)
        #expect(entry.meal == .lunch)
        #expect(abs(entry.nutrients.kcal - lunch.nutrients.kcal) < 0.001)
        #expect(model.isLogged(lunch, on: wednesday))
        #expect(!model.isLogged(lunch, on: day(1)))
        try model.deleteEntry(entry)
        #expect(!model.isLogged(lunch, on: wednesday))
    }

    @Test func newCaloriesChangePortionsFromTodayOn() async throws {
        let model = try await makeModel()
        let before = week(model)
        let breakfast = try #require(before[3].first)
        try model.logPlannedMeal(breakfast, on: wednesday, now: wednesday)
        let calories = try #require(model.targets(on: wednesday)).calories

        try setOffset(100)
        let changed = try await launch()
        #expect(changed.targets(on: wednesday)?.calories == calories + 100)
        let after = week(changed)
        #expect(after.map { $0.map(\.recipeID) } == before.map { $0.map(\.recipeID) })
        #expect(after[0..<3] == before[0..<3])
        for index in 3..<7 { #expect(after[index] != before[index]) }
        #expect(after[3].first == breakfast)
        #expect(try await week(launch()) == after)
    }

    @Test func aSmallChangeDoesNothing() async throws {
        let before = week(try await makeModel())
        try setOffset(20)
        #expect(try await week(launch()) == before)
    }

    @Test func aNewAllergyReplacesOnlyTheMealsThatContainIt() async throws {
        let model = try await makeModel()
        let before = week(model)
        func contains(_ allergen: Allergen, _ planned: PlannedMeal) -> Bool {
            planned.items.contains { model.ingredient($0.ingredient)?.allergens.contains(allergen) == true }
        }
        let allergen = try #require(Allergen.allCases.first { allergen in
            let hits = before[3...].joined().filter { contains(allergen, $0) }.count
            return hits > 0 && hits < 16
        })
        var edited = try #require(model.profile)
        edited.allergens = [allergen]
        try model.updateProfile(edited, now: wednesday)

        let after = week(model)
        #expect(after[0..<3] == before[0..<3])
        for (old, new) in zip(before[3...].joined(), after[3...].joined()) {
            #expect(old.meal == new.meal)
            #expect(!contains(allergen, new))
            #expect((old.recipeID == new.recipeID) == !contains(allergen, old))
        }
    }

    @Test func oldWeeksAndTicksAreDeleted() async throws {
        let model = try await makeModel()
        #expect(!meals(model, 0).isEmpty)
        let context = container.mainContext
        context.insert(GroceryCheckRecord(weekKey: 20_260_111, ingredientID: "egg"))
        try context.save()
        func keys() throws -> [Int] {
            try context.fetch(FetchDescriptor<MealPlanRecord>(sortBy: [SortDescriptor(\.weekKey)])).map(\.weekKey)
        }
        _ = model.plannedMeals(on: day(7), now: day(7))
        #expect(try keys() == [20_260_111, 20_260_118])
        #expect(try context.fetchCount(FetchDescriptor<GroceryCheckRecord>()) == 1)
        _ = model.plannedMeals(on: day(14), now: day(14))
        #expect(try keys() == [20_260_118, 20_260_125])
        #expect(try context.fetchCount(FetchDescriptor<GroceryCheckRecord>()) == 0)
    }

    @Test func deleteAllDataClearsThePlan() async throws {
        let model = try await makeModel()
        #expect(!meals(model, 0).isEmpty)
        container.mainContext.insert(GroceryCheckRecord(weekKey: 20_260_111, ingredientID: "egg"))
        try container.mainContext.save()
        try await model.deleteAllData()
        #expect(model.mealWeeks.isEmpty)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<MealPlanRecord>()) == 0)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<GroceryCheckRecord>()) == 0)
    }

    @Test func databaseFromBeforeThePlanStillOpens() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "plan-\(UUID().uuidString)")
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
                ProfileRecord.self, WeightRecord.self, AdjustmentRecord.self, WorkoutRecord.self, SwapRecord.self,
                FoodEntryRecord.self, SavedFoodRecord.self
            ])
            old.mainContext.insert(try ProfileRecord(profile, termsVersion: "1.0", now: wednesday))
            old.mainContext.insert(WeightRecord(WeightSample(date: wednesday, kg: 79)))
            try old.mainContext.save()
        }
        let model = try await launch(open(AppSchema.models))
        #expect(model.profile == profile)
        #expect(model.samples.map(\.kg) == [79])
        #expect(meals(model, 0).count == 4)
    }
}
