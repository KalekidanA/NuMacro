// Sources/App/AppModel+Food.swift — the food log, food search, recents, favorites and the weekly check-in.
import Foundation
import NuMacroKit
import OSLog
import SwiftData

private let foodLogger = Logger(subsystem: "com.upbeamtech.numacro", category: "food")

/// A food logged lately, with the amount used last time.
struct RecentFood: Equatable, Sendable, Identifiable {
    let food: Food
    let amount: FoodAmount

    var id: String { food.id }
}

/// What `loadFoods` reads off the main thread: the bundled search and the branded row index.
struct FoodLoad: Sendable {
    let bundled: FoodSearch
    let branded: BrandedSearch
    let bundledFailed: Bool
}

/// A copy of the loaded food searches that can be searched off the main actor.
struct FoodSearchBundle: Sendable {
    let own: FoodSearch
    let bundled: FoodSearch?
    let branded: BrandedSearch?
    /// Foods the user logged before, so they rank right after exact name starts.
    let preferredIDs: Set<String>

    init(
        own: FoodSearch, bundled: FoodSearch?, branded: BrandedSearch?, preferredIDs: Set<String> = []
    ) {
        self.own = own
        self.bundled = bundled
        self.branded = branded
        self.preferredIDs = preferredIDs
    }

    /// Up to 50 foods in the P68 order: exact name starts first, then foods logged before, then common
    /// whole foods, then the rest; own foods come before bundled, which come before branded.
    func search(_ query: String, limit: Int = 50) -> [Food] {
        let ownResults = own.results(for: query, limit: limit, preferredIDs: preferredIDs)
        var remaining = limit - ownResults.count
        let bundledLimit = min(remaining, 30)
        let bundledResults = bundledLimit > 0
            ? (bundled?.results(for: query, limit: bundledLimit, preferredIDs: preferredIDs) ?? [])
            : []
        remaining -= bundledResults.count
        let brandedLimit = min(remaining, 15)
        var brandedResults: [Food] = []
        if brandedLimit > 0, let branded {
            let known = Set(ownResults.map(\.id)).union(bundledResults.map(\.id))
            brandedResults = branded.results(for: query, limit: brandedLimit, preferredIDs: preferredIDs)
                .filter { !known.contains($0.id) }
        }
        return Self.merge(
            own: ownResults, bundled: bundledResults, branded: brandedResults,
            query: query, preferredIDs: preferredIDs, limit: limit
        )
    }

    /// Sorts the three lists together by tier, keeping each list's own order inside a tier.
    private static func merge(
        own: [Food], bundled: [Food], branded: [Food], query: String,
        preferredIDs: Set<String>, limit: Int
    ) -> [Food] {
        struct Hit {
            let food: Food
            let tier: Int
            let source: Int
            let order: Int
        }
        var hits: [Hit] = []
        func add(_ foods: [Food], source: Int) {
            for (order, food) in foods.enumerated() {
                let exact = FoodSearch.nameStartsWithQuery(name: food.name, query: query)
                let tier: Int
                if exact {
                    tier = 0
                } else if preferredIDs.contains(food.id) || source == 0 {
                    tier = 1
                } else if food.isCommon {
                    tier = 2
                } else {
                    tier = 3
                }
                hits.append(Hit(food: food, tier: tier, source: source, order: order))
            }
        }
        add(own, source: 0)
        add(bundled, source: 1)
        add(branded, source: 2)
        return hits
            .sorted { left, right in
                if left.tier != right.tier { return left.tier < right.tier }
                if left.source != right.source { return left.source < right.source }
                return left.order < right.order
            }
            .prefix(limit)
            .map(\.food)
    }
}

extension AppModel {
    /// Days of food kept in memory and used for recents, counting today.
    private static let recentDays = 60

    // MARK: Finding foods

    var foodsAreReady: Bool { bundledSearch != nil && brandedSearch != nil }

    /// Loads the bundled and branded foods off the main thread. Safe to call often.
    func loadFoods() async {
        guard bundledSearch == nil || brandedSearch == nil else { return }
        let needsBranded = brandedSearch == nil
        let task = foodLoading ?? Task.detached(priority: .userInitiated) {
            let bundled: FoodSearch
            var bundledFailed = false
            do {
                bundled = FoodSearch(foods: try FoodCatalog.load())
            } catch {
                // Own foods and quick add still work without the bundled file.
                foodLogger.fault("Could not load foods: \(error.localizedDescription)")
                bundled = FoodSearch(foods: [])
                bundledFailed = true
            }
            let branded: BrandedSearch
            if needsBranded {
                do {
                    branded = BrandedSearch(rows: try BrandedCatalog.load())
                } catch {
                    // Bundled and own foods still work without the branded file.
                    foodLogger.fault("Could not load branded foods: \(error.localizedDescription)")
                    branded = BrandedSearch(rows: [])
                }
            } else {
                branded = BrandedSearch(rows: [])
            }
            return FoodLoad(bundled: bundled, branded: branded, bundledFailed: bundledFailed)
        }
        foodLoading = task
        let loaded = await task.value
        if bundledSearch == nil {
            bundledSearch = loaded.bundled
            foodLoadFailed = loaded.bundledFailed
        }
        if brandedSearch == nil { brandedSearch = loaded.branded }
        foodLoading = nil
    }

    /// Tries the bundled file again after a load failed.
    func retryLoadFoods() async {
        guard foodLoadFailed else { return }
        foodLoadFailed = false
        bundledSearch = nil
        brandedSearch = nil
        await loadFoods()
    }

    /// Foods the user logged before (last 60 days), cached until the food log changes.
    func loggedFoodIDs() -> Set<String> {
        if let cached = loggedFoodIDsCache, cached.revision == foodRevision { return cached.ids }
        var ids: Set<String> = []
        for entries in foodLog.values {
            for entry in entries {
                if let id = entry.food?.id { ids.insert(id) }
            }
        }
        loggedFoodIDsCache = LoggedFoodIDsCache(revision: foodRevision, ids: ids)
        return ids
    }

    /// The most recent portion logged for a food, when it was logged in the last 60 days.
    func lastLoggedAmount(for food: Food, now: Date = .now) -> FoodAmount? {
        recentFoods(on: now).first { $0.food.id == food.id }?.amount
    }

    /// A snapshot of the loaded searches that can be used off the main actor.
    var foodSearchBundle: FoodSearchBundle {
        FoodSearchBundle(
            own: ownFoodSearch, bundled: bundledSearch, branded: brandedSearch,
            preferredIDs: loggedFoodIDs()
        )
    }

    /// Up to 50 foods in the 2.11 order: the user's own first, then bundled up to 30, then branded up to 15.
    func searchFoods(_ query: String) -> [Food] {
        foodSearchBundle.search(query)
    }

    /// Same search, run off the main actor so typing never waits on it.
    func searchFoodsOffMain(_ query: String) async -> [Food] {
        let bundle = foodSearchBundle
        return await Task.detached(priority: .userInitiated) { bundle.search(query) }.value
    }

    // MARK: Barcodes

    /// A saved food answers from the phone, then the branded file offline, then Open Food Facts once,
    /// then shared foods from other NuMacro users (only with the opt-in on).
    /// A branded or shared food isn't saved until the user logs it, when it is saved like a scanned food.
    func food(barcode: String) async throws -> BarcodeResult {
        guard let code = Barcode.normalized(barcode) else { return .notFound }
        let foodID = "barcode:\(code)"
        if let saved = savedFoods.first(where: { $0.food.id == foodID }) {
            return .found(saved.food)
        }
        await loadFoods()
        if let branded = brandedSearch?.food(barcode: code) {
            return .found(branded)
        }
        let result: BarcodeResult
        do {
            let data = try await lookup.product(code: code)
            result = try OpenFoodFactsParser.parse(data, code: code)
        } catch {
            // Open Food Facts couldn't answer. Shared foods get a turn before the error is passed on.
            if let shared = await communityFood(barcode: code) { return .found(shared) }
            throw error
        }
        if case .found(let food) = result {
            try saveFood(food)
            return result
        }
        if case .notFound = result, let shared = await communityFood(barcode: code) {
            return .found(shared)
        }
        return result
    }

    // MARK: Describing a meal

    /// False without Apple Intelligence, or while its model is still downloading.
    var canDescribeMeals: Bool { describer.isAvailable }

    /// Foods and amounts for a meal in the user's words, to confirm before logging. Empty when no food was named.
    func describeMeal(_ text: String) async throws -> [DescribedMatch] {
        await loadFoods()
        let described: [DescribedItem]
        do {
            described = try await describer.items(in: text)
        } catch {
            foodLogger.error("Could not read a described meal: \(error.localizedDescription)")
            throw error
        }
        let items = DescribedMeal.written(described, in: text)
        return DescribedMeal.match(items, in: bundledSearch ?? FoodSearch(foods: []), own: ownFoodSearch)
    }

    // MARK: A day of food

    /// A day's food, oldest first. Older days are cached until the food log changes.
    func foodEntries(on day: Date = .now) -> [FoodEntry] {
        let key = dayKey(day)
        if key >= firstLoadedDay { return foodLog[key] ?? [] }
        // Older days aren't kept in memory. Reading the revision redraws the screen after an edit.
        _ = oldDayRevision
        if let cached = oldDayCache[key], cached.revision == foodRevision { return cached.entries }
        do {
            let entries = try fetchEntries(dayKey: key)
            storeOldDay(entries, key: key)
            return entries
        } catch {
            foodLogger.error("Could not read the food of day \(key): \(error.localizedDescription)")
            return []
        }
    }

    /// Loads an older day off the render path into the same cache `foodEntries` reads.
    func prefetchFoodDay(_ day: Date) async {
        let key = dayKey(day)
        guard key < firstLoadedDay, oldDayCache[key]?.revision != foodRevision else { return }
        await Task.yield()
        guard key < firstLoadedDay, oldDayCache[key]?.revision != foodRevision else { return }
        do {
            let entries = try fetchEntries(dayKey: key)
            storeOldDay(entries, key: key)
            oldDayRevision += 1
        } catch {
            foodLogger.error("Could not read the food of day \(key): \(error.localizedDescription)")
        }
    }

    /// Keeps a small cache of older days, dropping the oldest keys past the limit.
    private func storeOldDay(_ entries: [FoodEntry], key: Int) {
        oldDayCache[key] = CachedFoodDay(revision: foodRevision, entries: entries)
        while oldDayCache.count > 12, let oldest = oldDayCache.keys.sorted().first, oldest != key {
            oldDayCache[oldest] = nil
        }
    }

    func foodTotals(on day: Date = .now) -> Nutrients {
        foodEntries(on: day).reduce(.zero) { $0 + $1.nutrients }
    }

    /// Negative when over. Nil before onboarding.
    func caloriesLeft(on day: Date = .now, now: Date = .now) -> Int? {
        dayTarget(on: day, now: now).map { $0.calories - Int(foodTotals(on: day).kcal.rounded()) }
    }

    /// Grams. Negative when over. Nil before onboarding.
    func proteinLeft(on day: Date = .now, now: Date = .now) -> Int? {
        dayTarget(on: day, now: now).map { $0.proteinGrams - Int(foodTotals(on: day).protein.rounded()) }
    }

    /// A past day keeps the target it was logged with. Today always follows the current plan.
    func dayTarget(on day: Date = .now, now: Date = .now) -> DayTarget? {
        if dayKey(day) < dayKey(now), let logged = foodEntries(on: day).last { return logged.target }
        return targets(on: day).map { DayTarget(calories: $0.calories, proteinGrams: $0.proteinGrams) }
    }

    // MARK: Logging

    /// `date` is when it was eaten: now, or a time on the past day being filled in. Returns the saved entry.
    @discardableResult
    func logFood(_ food: Food, amount: FoodAmount, meal: Meal, on date: Date = .now, now: Date = .now) throws -> FoodEntry? {
        // A branded or shared food isn't saved at lookup, so logging it once saves it like a scanned food.
        if food.id.hasPrefix("barcode:"), dayTarget(on: date, now: now) != nil,
           !savedFoods.contains(where: { $0.food.id == food.id }) {
            try saveFood(food)
        }
        return try addEntry(
            name: food.name, food: food, amount: amount, nutrients: food.nutrients(for: amount),
            meal: meal, on: date, now: now
        )
    }

    /// Logs calories without a food. Returns the saved entry.
    @discardableResult
    func quickAdd(name: String, nutrients: Nutrients, meal: Meal, on date: Date = .now, now: Date = .now) throws -> FoodEntry? {
        try addEntry(name: name, food: nil, amount: nil, nutrients: nutrients, meal: meal, on: date, now: now)
    }

    /// Saves an unknown scanned barcode as the user's own food from quick-add numbers (one 100 g serving),
    /// so scanning it again opens its portion sheet instead of asking again.
    @discardableResult
    func saveQuickAddFood(barcode: String, name: String, nutrients: Nutrients, now: Date = .now) throws -> Food {
        let code = Barcode.normalized(barcode) ?? barcode
        let food = Food(
            id: "barcode:\(code)", name: name, per100g: nutrients,
            portions: [FoodPortion(label: "serving", grams: 100)],
            source: .yours
        )
        try saveFood(food, now: now)
        return food
    }

    @discardableResult
    private func addEntry(
        name: String, food: Food?, amount: FoodAmount?, nutrients: Nutrients, meal: Meal, on date: Date, now: Date
    ) throws -> FoodEntry? {
        guard let target = dayTarget(on: date, now: now) else { return nil }
        // Two entries never share a time, so their order and the last amount are always clear.
        var loggedAt = date
        let taken = Set(foodEntries(on: date).map(\.loggedAt))
        while taken.contains(loggedAt) { loggedAt.addTimeInterval(0.001) }
        let entry = FoodEntry(
            id: UUID(), loggedAt: loggedAt, meal: meal, name: name, food: food, amount: amount,
            nutrients: nutrients, target: target
        )
        try insert(entry, dayKey: dayKey(date))
        return entry
    }

    /// Changes the amount or meal. A quick add has no amount, so use `updateQuickAdd` for its numbers.
    func updateEntry(_ entry: FoodEntry, amount: FoodAmount?, meal: Meal) throws {
        try change(entry) { saved in
            saved.meal = meal
            guard let food = saved.food, let amount else { return }
            saved.amount = amount
            saved.nutrients = food.nutrients(for: amount)
        }
    }

    /// Changes a quick add. Entries with a food keep their own name and numbers.
    func updateQuickAdd(_ entry: FoodEntry, name: String, nutrients: Nutrients, meal: Meal) throws {
        try change(entry) { saved in
            guard saved.food == nil else { return }
            saved.name = name
            saved.nutrients = nutrients
            saved.meal = meal
        }
    }

    func deleteEntry(_ entry: FoodEntry) throws {
        guard let record = try entryRecord(entry.id) else { return }
        let key = record.dayKey
        try save { context.delete(record) }
        deletedEntryDays[entry.id] = key
        try reloadFoodDay(key)
    }

    /// Undoes a delete, on the same day as before.
    func restoreEntry(_ entry: FoodEntry) throws {
        guard try entryRecord(entry.id) == nil else { return }
        try insert(entry, dayKey: deletedEntryDays[entry.id] ?? dayKey(entry.loggedAt))
        deletedEntryDays[entry.id] = nil
    }

    private func insert(_ entry: FoodEntry, dayKey key: Int) throws {
        try save { context.insert(try FoodEntryRecord(entry, dayKey: key)) }
        try reloadFoodDay(key)
    }

    private func change(_ entry: FoodEntry, _ edit: (inout FoodEntry) -> Void) throws {
        guard let record = try entryRecord(entry.id) else { return }
        var edited = try record.kit
        edit(&edited)
        try save { try record.update(edited) }
        try reloadFoodDay(record.dayKey)
    }

    // MARK: Recents and favorites

    /// Up to 30 foods from the last 60 days, newest first, once each. Quick adds have no food to repeat.
    /// Cached until the food log or the saved foods change.
    func recentFoods(on today: Date = .now) -> [RecentFood] {
        let first = firstRecentDay(before: today)
        let key = CacheKey(revision: foodCacheRevision, dayKey: first)
        if let cached = recentsCache, cached.key == key { return cached.value }
        let saved = Dictionary(savedFoods.map { ($0.food.id, $0.food) }, uniquingKeysWith: { first, _ in first })
        var seen: Set<String> = []
        var recents: [RecentFood] = []
        outer: for key in foodLog.keys.sorted(by: >) where key >= first {
            for entry in (foodLog[key] ?? []).reversed() {
                guard let food = entry.food, let amount = entry.amount, seen.insert(food.id).inserted else { continue }
                // A custom food that was corrected later is offered with its new numbers.
                recents.append(RecentFood(food: saved[food.id] ?? food, amount: amount))
                if recents.count == 30 { break outer }
            }
        }
        recentsCache = RecentsCache(key: key, value: recents)
        return recents
    }

    /// Sorted by name. Cached until the saved foods change.
    var favoriteFoods: [Food] {
        let revision = savedFoodsRevision
        if let cached = favoritesCache, cached.key == revision { return cached.value }
        let value = savedFoods.filter(\.isFavorite).map(\.food).sorted { ($0.name, $0.id) < ($1.name, $1.id) }
        favoritesCache = FavoritesCache(key: revision, value: value)
        return value
    }

    func isFavorite(_ food: Food) -> Bool {
        savedFoods.contains { $0.isFavorite && $0.food.id == food.id }
    }

    func setFavorite(_ food: Food, _ isFavorite: Bool, now: Date = .now) throws {
        let record = try savedFoodRecord(food.id)
        guard (record?.isFavorite ?? false) != isFavorite else { return }
        try save {
            if let record {
                // Scanned and custom foods exist only here, so they stay saved.
                if !isFavorite, Self.isBundled(food) { context.delete(record) } else { record.isFavorite = isFavorite }
            } else {
                context.insert(try SavedFoodRecord(food, isFavorite: true, now: now))
            }
        }
        try reloadSavedFoods()
    }

    /// Saves a custom or scanned food, or its new version. Food already logged keeps its numbers.
    func saveFood(_ food: Food, now: Date = .now) throws {
        let record = try savedFoodRecord(food.id)
        try save {
            if let record {
                try record.update(food, now: now)
            } else {
                context.insert(try SavedFoodRecord(food, isFavorite: false, now: now))
            }
        }
        try reloadSavedFoods()
    }

    // MARK: Following the plan

    /// Each day with food in the last 60 days, oldest first, up to and including `today`.
    func intakeDays(on today: Date = .now) -> [DayIntake] {
        let last = dayKey(today)
        return foodLog.keys.sorted().compactMap { key in
            guard key <= last, let entries = foodLog[key], let target = entries.last?.target,
                  let day = date(forDayKey: key) else { return nil }
            let total = entries.reduce(Nutrients.zero) { $0 + $1.nutrients }
            return DayIntake(day: day, kcal: total.kcal, proteinGrams: total.protein, target: target)
        }
    }

    /// Average of food and workout adherence, or whichever can be judged. For the weight chart;
    /// strength uses `trainingAdherence`.
    func planAdherence(on today: Date = .now) -> Double? {
        guard let profile else { return nil }
        let food = Intake.adherence(
            intakeDays(on: today), planStart: profile.startDate, today: today, calendar: calendar
        )
        let known = [food, trainingAdherence(on: today)].compactMap { $0 }
        return known.isEmpty ? nil : known.reduce(0, +) / Double(known.count)
    }

    /// The week before the newest weekly check. Nil once seen, when over 7 days old, or with no check yet.
    func weeklyCheckIn(on today: Date = .now) -> WeeklyCheckIn? {
        let key = CacheKey(
            revision: cacheRevision, dayKey: dayCacheKey(for: today), extra: seenCheckInWeek ?? -1
        )
        if let cached = weeklyCheckInCache, cached.key == key { return cached.value }
        guard let profile, let currentWeightKg, let latestAdjustment, let latestCheck,
              latestCheck.weekIndex != seenCheckInWeek else {
            weeklyCheckInCache = WeeklyCheckInCache(key: key, value: nil)
            return nil
        }
        let checkIn = WeeklyCheckIn.make(
            result: latestAdjustment,
            weekIndex: latestCheck.weekIndex,
            checkedOn: latestCheck.checkedOn,
            previousOffsetKcal: latestCheck.previousOffsetKcal,
            profile: profile,
            weightKg: currentWeightKg,
            samples: samples,
            intake: intakeDays(on: today),
            workouts: workouts.map(\.startedAt),
            workoutsPerWeek: program(on: today)?.days.count ?? 0,
            today: today,
            calendar: calendar
        )
        weeklyCheckInCache = WeeklyCheckInCache(key: key, value: checkIn)
        return checkIn
    }

    // MARK: Storage

    /// Reads all food again. Only needed at launch and after deleting everything.
    func reloadFood(now: Date = .now) throws {
        let first = firstRecentDay(before: now)
        let records = try context.fetch(FetchDescriptor<FoodEntryRecord>(
            predicate: #Predicate { $0.dayKey >= first },
            sortBy: [SortDescriptor(\.loggedAt)]
        ))
        foodLog = try Dictionary(grouping: records, by: \.dayKey).mapValues { try $0.map { try $0.kit } }
        firstLoadedDay = first
        foodRevision += 1
        oldDayCache = [:]
        oldDayRevision += 1
        deletedEntryDays = [:]
        try reloadSavedFoods()
    }

    private func reloadFoodDay(_ key: Int) throws {
        if key >= firstLoadedDay { foodLog[key] = try fetchEntries(dayKey: key) }
        foodRevision += 1
        oldDayRevision += 1
    }

    private func reloadSavedFoods() throws {
        savedFoods = try context.fetch(FetchDescriptor<SavedFoodRecord>(sortBy: [SortDescriptor(\.foodID)]))
            .map { try $0.kit }
        savedFoodsRevision += 1
        ownFoodSearch = FoodSearch(foods: savedFoods.map(\.food).filter { !Self.isBundled($0) })
    }

    private func fetchEntries(dayKey key: Int) throws -> [FoodEntry] {
        try context.fetch(FetchDescriptor<FoodEntryRecord>(
            predicate: #Predicate { $0.dayKey == key },
            sortBy: [SortDescriptor(\.loggedAt)]
        )).map { try $0.kit }
    }

    private func entryRecord(_ id: UUID) throws -> FoodEntryRecord? {
        try context.fetch(FetchDescriptor<FoodEntryRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func savedFoodRecord(_ id: String) throws -> SavedFoodRecord? {
        try context.fetch(FetchDescriptor<SavedFoodRecord>(predicate: #Predicate { $0.foodID == id })).first
    }

    private func dayKey(_ date: Date) -> Int { FoodEntryRecord.dayKey(for: date, calendar: calendar) }

    /// The start of a saved day, in the user's current time zone.
    private func date(forDayKey key: Int) -> Date? {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian.date(from: DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100))
    }

    private func firstRecentDay(before today: Date) -> Int {
        dayKey(calendar.date(byAdding: .day, value: 1 - Self.recentDays, to: today) ?? today)
    }

    private static func isBundled(_ food: Food) -> Bool { food.id.hasPrefix("usda:") }
}
