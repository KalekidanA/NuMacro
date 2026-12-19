// Sources/App/AppModel+MealPlan.swift — the saved meal plan, groceries, cook-ahead plan and today's tip.
import Foundation
import NuMacroKit
import OSLog
import SwiftData

private let mealPlanLogger = Logger(subsystem: "com.upbeamtech.numacro", category: "mealplan")
private let tipDatesKey = "tipDates"

extension AppModel {
    /// Where a day sits in its calendar week.
    private struct WeekPosition {
        let firstDay: Date
        let weekKey: Int
        /// 0 for the first day of the week.
        let dayIndex: Int
    }

    // MARK: Recipes

    /// Loads foods and recipes off the main thread. Safe to call often.
    func loadMealPlanner() async {
        guard !mealPlannerIsReady else { return }
        let task = mealPlannerLoading ?? Task {
            async let catalog = Self.loadRecipes()
            await loadFoods()
            guard let search = bundledSearch, let recipes = await catalog else { return nil }
            return await Self.makePlanner(recipes, search)
        }
        mealPlannerLoading = task
        let planner = await task.value
        guard !mealPlannerIsReady else { return }
        mealPlanner = planner
        mealPlannerIsReady = true
        mealPlannerLoading = nil
        mealPlanRevision += 1
    }

    @concurrent private nonisolated static func loadRecipes() async -> RecipeCatalog? {
        do {
            return try RecipeCatalog.load()
        } catch {
            mealPlanLogger.fault("Could not load recipes: \(error.localizedDescription)")
            return nil
        }
    }

    /// Nil without foods. An empty planner would throw every saved meal away.
    @concurrent private nonisolated static func makePlanner(
        _ catalog: RecipeCatalog, _ search: FoodSearch
    ) async -> MealPlanner? {
        let foods = search.foods
        return foods.isEmpty ? nil : MealPlanner(catalog: catalog, foods: foods)
    }

    func recipe(_ id: String) -> Recipe? { mealPlanner?.recipe(id) }
    func ingredient(_ id: String) -> Ingredient? { mealPlanner?.ingredient(id) }

    // MARK: The plan

    /// A day's meals in meal order. Empty until the planner is ready, before onboarding, and for past weeks without a plan.
    /// Read only: the week is made and saved by `prepareMealPlan(on:now:)` from a task or an action.
    func plannedMeals(on day: Date = .now, now: Date = .now) -> [PlannedMeal] {
        guard let position = weekPosition(of: day), let week = storedWeek(at: position, now: now),
              week.days.indices.contains(position.dayIndex) else { return [] }
        return week.days[position.dayIndex]
    }

    /// Makes the week for `day` when it doesn't exist yet, follows new targets, diets and allergies, and saves it.
    /// Call from a task or an action, never while drawing a view.
    func prepareMealPlan(on day: Date = .now, now: Date = .now) {
        guard let position = weekPosition(of: day) else { return }
        _ = preparedWeek(at: position, now: now)
    }

    /// Up to 5 other meals with about the same calories and macros, best first.
    func mealSwaps(for planned: PlannedMeal, on day: Date = .now, now: Date = .now) -> [PlannedMeal] {
        guard let mealPlanner, let profile else { return [] }
        return mealPlanner.swaps(for: planned, on: plannedMeals(on: day, now: now), profile: profile)
    }

    /// Changes this meal on this day only.
    func swapMeal(_ planned: PlannedMeal, with other: PlannedMeal, on day: Date = .now, now: Date = .now) throws {
        guard let position = weekPosition(of: day), var week = preparedWeek(at: position, now: now),
              week.swap(planned, with: other, on: position.dayIndex) else { return }
        try saveMealWeek(week, key: position.weekKey, now: now)
        mealWeeks[position.weekKey] = week
        mealPlanRevision += 1
    }

    // MARK: Logging

    /// Logs the whole meal as one entry. Does nothing when it is already logged, so a double tap can't count twice.
    /// Returns the saved entry so the screen can offer Undo.
    @discardableResult
    func logPlannedMeal(_ planned: PlannedMeal, on date: Date = .now, now: Date = .now) throws -> FoodEntry? {
        guard let food = mealPlanner?.food(for: planned), !isLogged(planned, on: date) else { return nil }
        return try logFood(food, amount: food.defaultAmount, meal: planned.meal, on: date, now: now)
    }

    func isLogged(_ planned: PlannedMeal, on day: Date = .now) -> Bool {
        foodEntries(on: day).contains {
            $0.meal == planned.meal && $0.food?.id.hasPrefix("recipe:\(planned.recipeID):") == true
        }
    }

    // MARK: Grocery list and prep plan

    /// The grocery list from `day` to the end of its week, leaving out meals already logged, with its ticks.
    /// Cached until the plan, food or profile changes; ticking an item updates the cache in place.
    func groceryList(from day: Date = .now, now: Date = .now) -> GroceryList {
        let key = CacheKey(
            revision: cacheRevision, dayKey: dayCacheKey(for: day), extra: dayCacheKey(for: now)
        )
        if let cached = groceryCache, cached.key == key { return cached.value }
        guard let mealPlanner, let position = weekPosition(of: day) else { return .empty }
        let prefix = "\(position.weekKey):"
        let records = (try? context.fetch(FetchDescriptor<GroceryCheckRecord>(
            predicate: #Predicate { $0.key.starts(with: prefix) }
        ))) ?? []
        let bought = Set(records.compactMap { record -> String? in
            guard record.key.hasPrefix(prefix) else { return nil }
            return String(record.key.dropFirst(prefix.count))
        })
        let list = GroceryList(
            days: openDays(from: day, now: now).map(\.meals),
            planner: mealPlanner,
            units: profile?.unitSystem ?? .metric,
            bought: bought
        )
        groceryCache = GroceryCache(key: key, value: list)
        return list
    }

    /// Ticks or unticks an ingredient for the week that `day` is in.
    func setBought(_ bought: Bool, ingredient: String, from day: Date = .now) throws {
        guard let position = weekPosition(of: day) else { return }
        let key = "\(position.weekKey):\(ingredient)"
        let existing = try context.fetch(FetchDescriptor<GroceryCheckRecord>(
            predicate: #Predicate { $0.key == key }
        ))
        if bought, existing.isEmpty {
            try save { context.insert(GroceryCheckRecord(weekKey: position.weekKey, ingredientID: ingredient)) }
        } else if !bought, !existing.isEmpty {
            try save { existing.forEach(context.delete) }
        } else {
            return
        }
        mealPlanRevision += 1
        // A tick only changes one item, so update the cached list instead of rebuilding it.
        if let cached = groceryCache, cached.key.dayKey == dayCacheKey(for: day) {
            let updated = cached.value.settingBought(bought, for: ingredient)
            let refreshedKey = CacheKey(
                revision: cacheRevision, dayKey: cached.key.dayKey, extra: cached.key.extra
            )
            groceryCache = GroceryCache(key: refreshedKey, value: updated)
        }
    }

    /// Batches to cook from `day` to the end of its week, leaving out meals already logged.
    func prepPlan(from day: Date = .now, now: Date = .now) -> PrepPlan {
        _ = mealPlanRevision
        guard let mealPlanner else { return .empty }
        let entries = openDays(from: day, now: now).map { PrepPlan.DayPlan(day: $0.date, meals: $0.meals) }
        return PrepPlan(days: entries, planner: mealPlanner, calendar: calendar)
    }

    /// The days from `day` to the end of its week, with the meals that aren't logged yet.
    private func openDays(from day: Date, now: Date) -> [(date: Date, meals: [PlannedMeal])] {
        guard let position = weekPosition(of: day) else { return [] }
        let start = calendar.startOfDay(for: day)
        return (0..<(7 - position.dayIndex)).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let meals = plannedMeals(on: date, now: now).filter { !isLogged($0, on: date) }
            return (date, meals)
        }
    }

    // MARK: Tips

    /// Today's tip, if one fits. Remembers the first day each kind shows under `tipDates`.
    /// Nil before onboarding and on a day the weekly check-in card shows.
    /// Cached for the day and data revision. Call it from a task, never from view body, because it saves the seen day.
    func tip(on today: Date = .now) -> Tip? {
        let key = CacheKey(
            revision: cacheRevision, dayKey: dayCacheKey(for: today), extra: seenCheckInWeek ?? -1
        )
        if let cached = tipCache, cached.key == key { return cached.value }
        guard let profile, let targets = targets(on: today), weeklyCheckIn(on: today) == nil else {
            tipCache = TipCache(key: key, value: nil)
            return nil
        }
        let logged = Intake.loggedDays(
            intakeDays(on: today), last: 7, planStart: profile.startDate, today: today, calendar: calendar
        )
        let ingredients = Tips.proteinIngredients.compactMap { ingredient($0) }
        let averages = nutrientAverages(for: logged)
        let stored = storedTipDates()
        let facts = TipFacts(
            logged: logged,
            weighInsLast7: weighInsLastSevenDays(today),
            goal: profile.goal,
            targets: targets,
            fiberPerDay: averages.fiber,
            sodiumPerDay: averages.sodium,
            sodiumLimitMg: profile.doctorLimits.sodiumLimitMg,
            allowedProteinIngredient: Tips.allowedProteinIngredient(
                dietTags: profile.dietTags, allergens: profile.allergens, ingredients: ingredients
            ),
            recentTips: stored,
            today: today,
            calendar: calendar
        )
        guard let tip = Tips.today(facts) else {
            tipCache = TipCache(key: key, value: nil)
            return nil
        }
        if stored[tip.kind].map({ !calendar.isDate($0, inSameDayAs: today) }) ?? true {
            var dates = stored
            dates[tip.kind] = calendar.startOfDay(for: today)
            saveTipDates(dates)
        }
        tipCache = TipCache(key: key, value: tip)
        return tip
    }

    /// Removes the first-shown days of tips. Only needed after deleting everything.
    func forgetTips() {
        defaults.removeObject(forKey: tipDatesKey)
        tipCache = nil
    }

    /// Distinct weigh-in days in the last 7 days, since the plan started. Matches the weekly check.
    private func weighInsLastSevenDays(_ today: Date) -> Int {
        guard let profile else { return 0 }
        let todayStart = calendar.startOfDay(for: today)
        let planStart = calendar.startOfDay(for: profile.startDate)
        let planSamples = samples.filter {
            let day = calendar.startOfDay(for: $0.date)
            return day >= planStart && day <= todayStart
        }
        let recentStart = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
        return TrendWeight.dailyAverages(from: planSamples, calendar: calendar)
            .filter { $0.date >= recentStart }
            .count
    }

    /// Daily averages over the logged days. Each is nil unless at least 80% of the calories came from
    /// foods with a known value for it.
    private func nutrientAverages(for logged: [DayIntake]) -> (fiber: Double?, sodium: Double?) {
        guard !logged.isEmpty else { return (nil, nil) }
        var totalKcal = 0.0
        var fiberKcal = 0.0
        var fiber = 0.0
        var sodiumKcal = 0.0
        var sodium = 0.0
        for day in logged {
            for entry in foodEntries(on: day.day) {
                let kcal = entry.nutrients.kcal
                totalKcal += kcal
                if let value = entry.nutrients.fiber {
                    fiberKcal += kcal
                    fiber += value
                }
                if let value = entry.nutrients.sodiumMg {
                    sodiumKcal += kcal
                    sodium += value
                }
            }
        }
        let count = Double(logged.count)
        let fiberIsKnown = totalKcal > 0 && fiberKcal >= totalKcal * 0.8
        let sodiumIsKnown = totalKcal > 0 && sodiumKcal >= totalKcal * 0.8
        return (fiberIsKnown ? fiber / count : nil, sodiumIsKnown ? sodium / count : nil)
    }

    private func storedTipDates() -> [TipKind: Date] {
        guard let data = defaults.data(forKey: tipDatesKey),
              let decoded = try? JSONDecoder().decode([String: Date].self, from: data) else { return [:] }
        return Dictionary(
            decoded.compactMap { key, value in TipKind(rawValue: key).map { ($0, value) } },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private func saveTipDates(_ dates: [TipKind: Date]) {
        let encoded = Dictionary(uniqueKeysWithValues: dates.map { ($0.key.rawValue, $0.value) })
        guard let data = try? JSONEncoder().encode(encoded) else { return }
        defaults.set(data, forKey: tipDatesKey)
    }

    // MARK: Storage

    /// Only needed after deleting everything.
    func forgetMealWeeks() {
        mealWeeks = [:]
        mealPlanRevision += 1
        groceryCache = nil
        tipCache = nil
    }

    /// The saved week as it stands for `now`, following changes in memory only. Never writes or saves.
    private func storedWeek(at position: WeekPosition, now: Date) -> MealWeek? {
        _ = mealPlanRevision
        guard let mealPlanner, let profile, let targets = targets(on: now),
              let today = weekPosition(of: now) else { return nil }
        let key = position.weekKey
        guard let known = mealWeeks[key] ?? savedMealWeek(key) else { return nil }
        guard key >= today.weekKey else { return known }
        var week = known
        let index = MealWeek.rotationIndex(firstDay: position.firstDay, calendar: calendar)
        let changed = week.follow(
            profile: profile, targets: targets, from: key == today.weekKey ? today.dayIndex : 0,
            index: index, planner: mealPlanner
        ) { planned, dayIndex in
            guard let day = calendar.date(byAdding: .day, value: dayIndex, to: position.firstDay) else { return false }
            return isLogged(planned, on: day)
        }
        return changed ? week : known
    }

    /// The week for `position`, made or updated and saved when needed. Past weeks are only read.
    private func preparedWeek(at position: WeekPosition, now: Date) -> MealWeek? {
        guard let mealPlanner, let profile, let targets = targets(on: now),
              let today = weekPosition(of: now) else { return nil }
        let key = position.weekKey
        let index = MealWeek.rotationIndex(firstDay: position.firstDay, calendar: calendar)
        var week: MealWeek
        var needsSave = false
        var needsRevision = false
        if let known = mealWeeks[key] ?? savedMealWeek(key) {
            guard key >= today.weekKey else { return known }
            if mealWeeks[key] == nil { needsRevision = true }
            week = known
            let changed = week.follow(
                profile: profile, targets: targets, from: key == today.weekKey ? today.dayIndex : 0,
                index: index, planner: mealPlanner
            ) { planned, dayIndex in
                guard let day = calendar.date(byAdding: .day, value: dayIndex, to: position.firstDay) else { return false }
                return isLogged(planned, on: day)
            }
            if changed {
                needsSave = true
                needsRevision = true
            }
        } else {
            guard key >= today.weekKey else { return nil }
            week = MealWeek(index: index, planner: mealPlanner, profile: profile, targets: targets)
            needsSave = true
            needsRevision = true
        }
        if needsSave || needsRevision { mealWeeks[key] = week }
        if needsSave {
            do {
                try saveMealWeek(week, key: key, now: now)
            } catch {
                // The same inputs give the same week again at the next launch.
                mealPlanLogger.error("Could not save the meal plan of week \(key): \(error.localizedDescription)")
            }
        }
        if needsRevision { mealPlanRevision += 1 }
        return week
    }

    private func savedMealWeek(_ key: Int) -> MealWeek? {
        do {
            return try mealPlanRecord(key)?.kit
        } catch {
            mealPlanLogger.error("Could not read the meal plan of week \(key): \(error.localizedDescription)")
            return nil
        }
    }

    /// Also deletes plans and grocery ticks from before last week.
    private func saveMealWeek(_ week: MealWeek, key: Int, now: Date) throws {
        let oldest = calendar.date(byAdding: .day, value: -7, to: now).flatMap { weekPosition(of: $0) }?.weekKey ?? 0
        let record = try mealPlanRecord(key)
        let oldChecks = try context.fetch(FetchDescriptor<GroceryCheckRecord>()).filter { ($0.weekKey ?? 0) < oldest }
        let oldWeeks = try context.fetch(FetchDescriptor<MealPlanRecord>(predicate: #Predicate { $0.weekKey < oldest }))
        try save {
            if let record {
                try record.update(week)
            } else {
                context.insert(try MealPlanRecord(week, weekKey: key))
            }
            oldWeeks.forEach(context.delete)
            oldChecks.forEach(context.delete)
        }
    }

    private func mealPlanRecord(_ key: Int) throws -> MealPlanRecord? {
        try context.fetch(FetchDescriptor<MealPlanRecord>(predicate: #Predicate { $0.weekKey == key })).first
    }

    private func weekPosition(of day: Date) -> WeekPosition? {
        guard let firstDay = calendar.dateInterval(of: .weekOfYear, for: day)?.start,
              let dayIndex = calendar.dateComponents([.day], from: firstDay, to: calendar.startOfDay(for: day)).day
        else { return nil }
        return WeekPosition(
            firstDay: firstDay, weekKey: FoodEntryRecord.dayKey(for: firstDay, calendar: calendar), dayIndex: dayIndex
        )
    }
}
