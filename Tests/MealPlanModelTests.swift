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
        model.prepareMealPlan(on: wednesday, now: wednesday)
        return model
    }

    /// Preparing is the write; reading the day is then side-effect free.
    private func meals(_ model: AppModel, _ offset: Int, now: Date? = nil) -> [PlannedMeal] {
        model.prepareMealPlan(on: day(offset), now: now ?? wednesday)
        return model.plannedMeals(on: day(offset), now: now ?? wednesday)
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
        model.prepareMealPlan(on: day(7), now: day(7))
        #expect(try keys() == [20_260_111, 20_260_118])
        #expect(try context.fetchCount(FetchDescriptor<GroceryCheckRecord>()) == 1)
        model.prepareMealPlan(on: day(14), now: day(14))
        #expect(try keys() == [20_260_118, 20_260_125])
        #expect(try context.fetchCount(FetchDescriptor<GroceryCheckRecord>()) == 0)
    }

    @Test func readingThePlanDoesNotCreateOrSaveAWeek() async throws {
        let model = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar, now: wednesday
        )
        await model.loadMealPlanner()
        try model.completeOnboarding(profile, termsVersion: "1.0", now: wednesday)
        // Reading is side-effect free: no week is built or saved until prepare runs.
        #expect(model.plannedMeals(on: wednesday, now: wednesday).isEmpty)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<MealPlanRecord>()) == 0)
        model.prepareMealPlan(on: wednesday, now: wednesday)
        #expect(model.plannedMeals(on: wednesday, now: wednesday).count == 4)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<MealPlanRecord>()) == 1)
        // A prepared week is then read without another save.
        let revision = model.mealPlanRevision
        #expect(model.plannedMeals(on: day(1), now: wednesday).count == 4)
        #expect(model.mealPlanRevision == revision)
        model.prepareMealPlan(on: day(1), now: wednesday)
        #expect(model.mealPlanRevision == revision)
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

    @Test func groceryListCoversTheRestOfTheWeekAndLeavesOutLoggedMeals() async throws {
        let model = try await makeModel()
        let before = model.groceryList(from: wednesday, now: wednesday)
        // Wednesday to Saturday: the days before today in the same week aren't on the list.
        var totals: [String: Double] = [:]
        for offset in 0...3 {
            for meal in meals(model, offset) {
                for item in meal.items {
                    totals[item.ingredient, default: 0] += item.grams
                }
            }
        }
        #expect(!before.items.isEmpty)
        #expect(Set(before.items.map(\.ingredientID)) == Set(totals.keys))
        for item in before.items {
            #expect(abs(item.grams - (totals[item.ingredientID] ?? -1)) < 0.001)
        }

        let lunch = try #require(meals(model, 0).first { $0.meal == .lunch })
        try model.logPlannedMeal(lunch, on: wednesday, now: wednesday)
        let after = model.groceryList(from: wednesday, now: wednesday)
        for item in lunch.items {
            let old = try #require(before.items.first { $0.ingredientID == item.ingredient }).grams
            let new = after.items.first { $0.ingredientID == item.ingredient }?.grams ?? 0
            #expect(abs((old - new) - item.grams) < 0.001)
        }
    }

    @Test func groceryListOnTheLastDayOfTheWeekCoversTomorrowsWeek() async throws {
        let model = try await makeModel()
        let saturday = day(3)
        #expect(PlanText.groceryStartDay(today: wednesday, calendar: calendar) == calendar.startOfDay(for: wednesday))
        let start = PlanText.groceryStartDay(today: saturday, calendar: calendar)
        #expect(start == calendar.startOfDay(for: day(4)))

        model.prepareMealPlan(on: start, now: saturday)
        let list = model.groceryList(from: start, now: saturday)
        var totals: [String: Double] = [:]
        for offset in 4...10 {
            for meal in model.plannedMeals(on: day(offset), now: saturday) {
                for item in meal.items {
                    totals[item.ingredient, default: 0] += item.grams
                }
            }
        }
        #expect(!list.items.isEmpty)
        #expect(Set(list.items.map(\.ingredientID)) == Set(totals.keys))
    }

    @Test func aGroceryTickStaysAfterARelaunch() async throws {
        let model = try await makeModel()
        let item = try #require(model.groceryList(from: wednesday, now: wednesday).items.first)
        try model.setBought(true, ingredient: item.ingredientID, from: wednesday)
        let ticked = model.groceryList(from: wednesday, now: wednesday)
        #expect(ticked.items.first { $0.ingredientID == item.ingredientID }?.isBought == true)
        #expect(ticked.boughtCount == 1)

        let relaunched = try await launch()
        let after = relaunched.groceryList(from: wednesday, now: wednesday)
        #expect(after.items.first { $0.ingredientID == item.ingredientID }?.isBought == true)
        #expect(after.boughtCount == 1)

        try relaunched.setBought(false, ingredient: item.ingredientID, from: wednesday)
        let clearedModel = try await launch()
        clearedModel.prepareMealPlan(on: wednesday, now: wednesday)
        let cleared = clearedModel.groceryList(from: wednesday, now: wednesday)
        #expect(cleared.items.first { $0.ingredientID == item.ingredientID }?.isBought == false)
        #expect(cleared.boughtCount == 0)
    }

    @Test func aGroceryTickSurvivesAPlanChange() async throws {
        let model = try await makeModel()
        let before = model.groceryList(from: wednesday, now: wednesday)
        let item = try #require(before.items.first)
        try model.setBought(true, ingredient: item.ingredientID, from: wednesday)

        // A new calorie target changes portions and updates the saved week; the tick stays.
        try setOffset(100)
        let changed = try await launch()
        changed.prepareMealPlan(on: wednesday, now: wednesday)
        let after = changed.groceryList(from: wednesday, now: wednesday)
        let ticked = try #require(after.items.first { $0.ingredientID == item.ingredientID })
        #expect(ticked.isBought)
        #expect(after.boughtCount == 1)
        let section = try #require(after.sections.first { $0.items.contains { $0.ingredientID == item.ingredientID } })
        #expect(section.items.last?.ingredientID == item.ingredientID)
        #expect(section.boughtCount == 1)
    }

    @Test func prepPlanListsBatchesForTheWeek() async throws {
        let model = try await makeModel()
        let sunday = day(-3)
        let plan = model.prepPlan(from: sunday, now: wednesday)
        #expect(!plan.batches.isEmpty)
        let firstDay = calendar.startOfDay(for: sunday)
        let lastDay = calendar.startOfDay(for: day(3))
        for batch in plan.batches {
            let recipe = try #require(model.recipe(batch.recipeID))
            #expect(recipe.keepsDays >= 1)
            #expect(batch.days.first == batch.cookDay)
            #expect(batch.days.allSatisfy { $0 >= firstDay && $0 <= lastDay })
            #expect(!batch.items.isEmpty)
            #expect(batch.items.allSatisfy { $0.grams > 0 && model.ingredient($0.ingredient) != nil })
        }
        // Logging every meal leaves nothing to cook ahead.
        for offset in -3...3 {
            for meal in model.plannedMeals(on: day(offset), now: wednesday) where !model.isLogged(meal, on: day(offset)) {
                try model.logPlannedMeal(meal, on: day(offset), now: wednesday)
            }
        }
        #expect(model.prepPlan(from: sunday, now: wednesday).batches.isEmpty)
    }

    @Test func groceryAndPrepCopyHasNoEmDash() async throws {
        let model = try await makeModel()
        let list = model.groceryList(from: wednesday, now: wednesday)
        let share = PlanText.groceryShareText(list)
        #expect(share.contains(PlanText.groceryListTitle))
        #expect(PlanText.groceryProgress(bought: 8, total: 21) == "8 of 21")
        var texts = [
            PlanText.groceryListTitle, PlanText.cookAheadTitle, PlanText.checkYouHave, PlanText.groceryDone,
            PlanText.groceryEmpty, PlanText.groceryFailure, PlanText.prepEmpty, PlanText.shareList, share,
            PlanText.cookDayText(wednesday, today: wednesday, calendar: calendar),
            PlanText.cookDayText(day(1), today: wednesday, calendar: calendar),
            PlanText.coveredDaysText([wednesday, day(1)], today: wednesday, calendar: calendar),
            PlanText.coveredDaysText([wednesday, day(1), day(2)], today: wednesday, calendar: calendar)
        ]
        for aisle in Aisle.allCases { texts.append(PlanText.aisleTitle(aisle)) }
        for text in texts {
            #expect(!text.isEmpty)
            #expect(!text.contains("—"))
        }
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
