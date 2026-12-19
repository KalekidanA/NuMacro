// Tests/SpeedLogicTests.swift — cached and moved logic gives the same results as before.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
struct SpeedLogicTests {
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

    private func day(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset) * 86_400) }

    private var profile: UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, experience: .returning, targetWeightKg: 86, trainingDaysPerWeek: 3,
            startDate: start
        )
    }

    private func makeModel(loadsInBackground: Bool = false) throws -> AppModel {
        let model = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar,
            now: start, loadsInBackground: loadsInBackground
        )
        if !loadsInBackground {
            try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        }
        return model
    }

    // MARK: B01, B02, B20: program and targets

    @Test func cachedProgramMatchesDirectBuild() throws {
        let model = try makeModel()
        let cached = try #require(model.program(on: start))
        let direct = ProgramBuilder.make(profile: profile, catalog: AppModel.catalog, swaps: [:])
        #expect(cached.split == direct.split)
        #expect(cached.days.map(\.kind) == direct.days.map(\.kind))
        #expect(cached.days.map { $0.exercises.map(\.exerciseID) } == direct.days.map { $0.exercises.map(\.exerciseID) })
        // Reading it again gives the same program.
        #expect(model.program(on: start) == cached)
    }

    @Test func cachedSetTargetMatchesDirectProgression() throws {
        let model = try makeModel()
        let planned = try #require(model.nextWorkoutDay(on: start)?.exercises.first)
        let exercise = try #require(model.exercise(planned.exerciseID))
        let current = try #require(model.currentWeightKg)
        let expected = Progression.next(
            exercise: exercise, prescription: planned.prescription, history: [],
            bodyWeightKg: current, today: start, isDeload: false, calendar: calendar,
            experience: profile.experience
        )
        #expect(model.setTarget(for: planned, on: start) == expected)

        // After logging a session the cached target follows the new revision.
        try model.startWorkout(now: start)
        for _ in 0..<planned.prescription.sets {
            try model.logSet(LoggedSet(loadKg: 60, reps: 8), exerciseID: planned.exerciseID, now: start)
        }
        try model.finishWorkout(now: start.addingTimeInterval(3_600))
        let history = try #require(model.workouts.first?.log(for: planned.exerciseID)).sets
        let updated = Progression.next(
            exercise: exercise, prescription: planned.prescription, history: [LoggedExercise(
                exerciseID: planned.exerciseID, date: start,
                minReps: planned.prescription.minReps, maxReps: planned.prescription.maxReps,
                sets: history, isDeload: false
            )],
            bodyWeightKg: current, today: day(1), isDeload: false, calendar: calendar,
            experience: profile.experience
        )
        #expect(model.setTarget(for: planned, on: day(1)) == updated)
    }

    @Test func workoutViewModelTargetMatchesModel() throws {
        let model = try makeModel()
        try model.startWorkout(now: start)
        let viewModel = WorkoutViewModel(model: model, now: { self.start })
        let planned = try #require(viewModel.currentPlanned)
        #expect(viewModel.currentTarget == model.setTarget(for: planned, on: start))
        #expect(viewModel.totalSets == (viewModel.currentTarget?.sets ?? planned.prescription.sets))
    }

    // MARK: B03, B09: Progress snapshot

    @Test func progressSnapshotMatchesDirectComputation() async throws {
        let model = try makeModel()
        try await model.logWeight(kg: 80, date: start)
        let change = CalorieChange.make(model: model, now: start)
        let snapshot = ProgressSnapshot.make(model: model, now: start)
        #expect(snapshot.latestCalorieChange == change)
        #expect(snapshot.chartData != nil)
        #expect(snapshot.lifts == model.strengthLifts(on: start))
        #expect(snapshot.muscleSummary == model.weeklyMuscleSummary(on: start))

        let direct = ProgressChartData.make(model: model, now: start)
        #expect(snapshot.chartData?.points == direct?.points)
        #expect(snapshot.chartData?.logged == direct?.logged)
    }

    // MARK: B04, B14, B21: Today snapshot and totals

    @Test func todaySnapshotAndTotalsMatchModelCalls() async throws {
        let model = try makeModel()
        try model.quickAdd(
            name: "Lunch", nutrients: Nutrients(kcal: 500, protein: 40, carbs: 50, fat: 15),
            meal: .lunch, on: start, now: start
        )
        let viewModel = TodayViewModel(model: model, now: { self.start })
        let totals = viewModel.dayTotals()
        #expect(totals.target == model.dayTarget(on: start, now: start))
        #expect(totals.caloriesLeft == model.caloriesLeft(on: start, now: start))
        #expect(totals.proteinLeft == model.proteinLeft(on: start, now: start))
        #expect(viewModel.caloriesLeft == totals.caloriesLeft)
        #expect(viewModel.proteinLeft == totals.proteinLeft)

        let snapshot = viewModel.makeSnapshot()
        #expect(snapshot.nextWorkoutKind == model.nextWorkoutDay(on: start)?.kind)
        #expect(snapshot.checkIn == model.weeklyCheckIn(on: start))
        #expect(snapshot.tip == model.tip(on: start))

        // Logging food changes the totals on the next read.
        try model.quickAdd(
            name: "Snack", nutrients: Nutrients(kcal: 100, protein: 5, carbs: 10, fat: 1),
            meal: .snack, on: start, now: start
        )
        #expect(viewModel.caloriesLeft == (totals.caloriesLeft ?? 0) - 100)
    }

    // MARK: B05, B13: food search, recents and favorites

    @Test func foodSearchBundleMatchesModelSearch() async throws {
        let model = try makeModel()
        await model.loadFoods()
        let bundle = model.foodSearchBundle
        for query in ["egg", "banana", "chicken breast", "zzzzzzzz"] {
            let expected = model.searchFoods(query)
            #expect(bundle.search(query) == expected)
            let offMain = await model.searchFoodsOffMain(query)
            #expect(offMain == expected)
        }
    }

    @Test func recentsAndFavoritesAreCachedWithSameResults() throws {
        let model = try makeModel()
        let egg = Food(
            id: "custom:egg", name: "Egg, boiled", per100g: Nutrients(kcal: 143, protein: 12, carbs: 1, fat: 10),
            portions: [FoodPortion(label: "large", grams: 50)]
        )
        let shake = Food(
            id: "custom:shake", name: "Morning shake", per100g: Nutrients(kcal: 100, protein: 10, carbs: 8, fat: 2),
            portions: [FoodPortion(label: "serving", grams: 300)]
        )
        try model.saveFood(shake, now: start)
        try model.saveFood(egg, now: start)
        try model.setFavorite(shake, true, now: start)
        try model.logFood(egg, amount: egg.defaultAmount, meal: .breakfast, on: start, now: start)
        try model.logFood(shake, amount: shake.defaultAmount, meal: .snack, on: start, now: start)

        let recents = model.recentFoods(on: start)
        let favorites = model.favoriteFoods
        // A second read comes from the cache and matches.
        #expect(model.recentFoods(on: start) == recents)
        #expect(model.favoriteFoods == favorites)
        #expect(recents.map(\.food) == [shake, egg])
        #expect(favorites == [shake])

        // A new log invalidates the recents cache.
        try model.logFood(egg, amount: egg.defaultAmount, meal: .lunch, on: day(1), now: day(1))
        #expect(model.recentFoods(on: day(1)).first?.food == egg)
    }

    // MARK: B10, B11: incremental reload and bounded history

    @Test func commitsOnlyReloadWhatChanged() async throws {
        let model = try makeModel()
        try await model.logWeight(kg: 79, date: start)
        #expect(model.samples.count == 1)

        let lesson = try #require(model.lesson("read-a-food-label"))
        try model.markLessonRead(lesson.id, now: start)
        #expect(model.isLessonRead(lesson.id))

        try model.startWorkout(now: start)
        let first = try #require(model.activeWorkout?.planned.first)
        try model.logSet(LoggedSet(loadKg: 50, reps: 8), exerciseID: first.exerciseID, now: start)
        #expect(model.activeWorkout?.log(for: first.exerciseID)?.sets.count == 1)
    }

    @Test func backgroundLoadReadsSavedDataAfterPrepare() async throws {
        let loaded = try makeModel()
        try await loaded.logWeight(kg: 80, date: start)

        let background = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults, calendar: calendar,
            now: start, loadsInBackground: true
        )
        #expect(!background.isLoaded)
        await background.prepare()
        #expect(background.isLoaded)
        #expect(background.profile == profile)
        #expect(background.samples.count == 1)
    }

    @Test func historyFetchIsBoundedAndOldestFirst() throws {
        let context = container.mainContext
        for offset in 0..<(AppModel.weightHistoryLimit + 5) {
            context.insert(WeightRecord(WeightSample(date: day(offset), kg: 80 - Double(offset) * 0.01)))
        }
        let payload = Workout.Payload(kind: .fullBodyA, isDeload: false, planned: [])
        for offset in 0..<(AppModel.workoutHistoryLimit + 5) {
            let workout = Workout(
                id: UUID(), startedAt: day(offset), finishedAt: day(offset).addingTimeInterval(600),
                dayIndex: 0, payload: payload
            )
            context.insert(try WorkoutRecord(workout))
        }
        context.insert(try WorkoutRecord(Workout(
            id: UUID(), startedAt: day(-1), finishedAt: nil, dayIndex: 0, payload: payload
        )))
        try context.save()

        let model = try makeModel()
        #expect(model.samples.count == AppModel.weightHistoryLimit)
        #expect(model.samples.first?.date == day(5))
        #expect(model.samples.last?.date == day(AppModel.weightHistoryLimit + 4))
        #expect(model.workouts.count == AppModel.workoutHistoryLimit)
        #expect(model.workouts.first?.startedAt == day(5))
        #expect(model.workouts.last?.startedAt == day(AppModel.workoutHistoryLimit + 4))
        #expect(model.activeWorkout != nil)
    }

    // MARK: B07: scan field flags

    @Test func scanFieldStatusMatchesScanTextRules() {
        let valid = ScanDraft(weightKg: 80, bodyFatPercent: 18.4, leanMassKg: 65, fatMassKg: 15)
        let checked = ScanValidator.check(valid)
        let status = ScanFieldStatus(checked: checked, dropped: [.visceralFat])
        #expect(status.outOfRange == ScanText.outOfRangeFields(in: checked.flags).union([.visceralFat]))
        #expect(!status.numbersDontAddUp)
        #expect(status.canSave == ScanText.hasRequiredValue(checked))

        let broken = ScanValidator.check(ScanDraft(weightKg: 80, bodyFatPercent: 18.4, fatMassKg: 40))
        let brokenStatus = ScanFieldStatus(checked: broken, dropped: [])
        #expect(brokenStatus.numbersDontAddUp)
        #expect(!brokenStatus.canSave)
    }

    // MARK: B16: grocery list cache

    @Test func groceryTicksUpdateCachedList() async throws {
        let wednesday = Date(timeIntervalSince1970: 1_768_392_000)
        var weekCalendar = Calendar(identifier: .gregorian)
        weekCalendar.timeZone = .gmt
        weekCalendar.firstWeekday = 1
        let model = try AppModel(
            container: try AppSchema.makeContainer(inMemory: true), health: FakeHealth(),
            defaults: try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)")),
            calendar: weekCalendar, now: wednesday
        )
        await model.loadMealPlanner()
        let user = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, startDate: wednesday
        )
        try model.completeOnboarding(user, termsVersion: "1.0", now: wednesday)
        model.prepareMealPlan(on: wednesday, now: wednesday)

        let before = model.groceryList(from: wednesday, now: wednesday)
        #expect(!before.items.isEmpty)
        #expect(model.groceryList(from: wednesday, now: wednesday) == before)

        let item = try #require(before.items.first)
        try model.setBought(true, ingredient: item.ingredientID, from: wednesday)
        let ticked = model.groceryList(from: wednesday, now: wednesday)
        #expect(ticked.boughtCount == 1)
        #expect(ticked.items.first { $0.ingredientID == item.ingredientID }?.isBought == true)
        #expect(ticked.items.count == before.items.count)
        #expect(Set(ticked.items.map(\.ingredientID)) == Set(before.items.map(\.ingredientID)))
        // Ticking updates the cached list in place and moves the item to the bottom of its section.
        let section = try #require(ticked.sections.first { $0.items.contains { $0.ingredientID == item.ingredientID } })
        #expect(section.items.last?.ingredientID == item.ingredientID)

        // Logging a meal changes the list even within the same week.
        let lunch = try #require(model.plannedMeals(on: wednesday, now: wednesday).first { $0.meal == .lunch })
        try model.logPlannedMeal(lunch, on: wednesday, now: wednesday)
        let afterLog = model.groceryList(from: wednesday, now: wednesday)
        #expect(afterLog.totalCount <= ticked.totalCount)
    }

    // MARK: B18: thumbnail cache keys

    @Test func thumbnailCacheBucketsAndKeysAreStable() {
        #expect(ThumbnailCache.bucket(0) == 64)
        #expect(ThumbnailCache.bucket(1) == 64)
        #expect(ThumbnailCache.bucket(65) == 128)
        #expect(ThumbnailCache.bucket(128) == 128)
        #expect(ThumbnailCache.bucket(129) == 192)
        #expect(ThumbnailCache.key(name: "hero-today", maxPixelSize: 128)
            == ThumbnailCache.key(name: "hero-today", maxPixelSize: 128))
        #expect(ThumbnailCache.key(name: "hero-today", maxPixelSize: 128)
            != ThumbnailCache.key(name: "hero-today", maxPixelSize: 256))
        #expect(ThumbnailCache.shared.image(named: "not a valid name!", maxPixelSize: 128) == nil)
    }

    // MARK: B19: Terms document

    @Test func termsVersionAndBlocksAreParsedOnce() {
        #expect(TermsDocument.versionLine(in: "# Terms\n\nVersion 2.3\n") == "2.3")
        #expect(TermsDocument.versionLine(in: "no version") == "1.0")
        #expect(TermsDocument.version == TermsDocument.versionLine(in: TermsDocument.text))
        #expect(!TermsDocument.text.isEmpty)
        #expect(!TermsDocument.blocks.isEmpty)
        #expect(TermsDocument.blocks == TermsDocument.blocks)
    }
}
