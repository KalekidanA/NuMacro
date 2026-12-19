// Sources/App/AppModel.swift — the app's single source of truth: saved data, Apple Health sync and Kit results.
import Foundation
import NuMacroKit
import Observation
import OSLog
import SwiftData

@MainActor
@Observable
final class AppModel {
    enum HealthStatus: Equatable {
        case unavailable, notConnected, connected
    }

    /// Why `connectHealth` could not finish a connection.
    enum HealthConnectError: Error, Equatable {
        /// The user turned off sharing weight with NuMacro, so Apple Health never reports reads.
        case weightAccessOff
    }

    struct SavedCheck: Equatable {
        let weekIndex: Int
        let checkedOn: Date
        let previousOffsetKcal: Int
    }

    /// nil until onboarding is finished.
    private(set) var profile: UserProfile?
    /// Goes up whenever saved data other than food is reloaded, so caches keyed on it refresh.
    private(set) var dataRevision = 0
    /// False while saved data loads after the first frame. Always true once `loadSavedData` or `init` finishes.
    private(set) var isLoaded: Bool
    /// True when saved data could not be read at launch.
    private(set) var loadFailed = false
    /// Every weigh-in, oldest first.
    private(set) var samples: [WeightSample] = []
    /// The newest finished weekly check.
    private(set) var latestAdjustment: WeeklyAdjustment?
    /// When that check ran, and what it started from.
    private(set) var latestCheck: SavedCheck?
    /// Week index of the last check-in the user closed.
    private(set) var seenCheckInWeek: Int?
    private(set) var healthStatus: HealthStatus
    /// True when Health is connected but the last sync returned no weigh-ins at all.
    /// Read access can't be checked directly, so Today offers a calm link to Settings.
    private(set) var healthReadEmpty = false
    /// Finished workouts, oldest first.
    private(set) var workouts: [Workout] = []
    /// The workout that is running, if any.
    private(set) var activeWorkout: Workout?
    /// When the running rest timer ends, if one is set. Saved in `UserDefaults` so it survives a relaunch.
    /// Written only through the rest-timer calls in `AppModel+Training`.
    var restEndsAt: Date?
    /// The exercise waiting for an RIR answer, if any. Saved so a relaunch shows the prompt again.
    /// Written only through `setPendingRIR`.
    var pendingRIRExerciseID: String?
    /// Exercises replaced for good: the program's own pick, then the user's choice.
    private(set) var swaps: [String: String] = [:]
    /// Saved body scans, newest first. Screens use the calls in `AppModel+Scans`.
    var scans: [BodyScan] = []
    /// The user allows sharing foods with other NuMacro users. Off by default and saved in `UserDefaults`.
    var sharedFoodsOptIn: Bool {
        didSet { defaults.set(sharedFoodsOptIn, forKey: Key.sharedFoodsOptIn) }
    }
    /// Learning progress. Screens use the calls in `AppModel+Learning`.
    var learningProgress = LearningProgress()
    /// Bundled lessons, loaded from `lessons.json` at launch.
    var lessonCatalog: LessonCatalog?
    /// How much guidance the app gives. Saved in `UserDefaults` under `coachMode`.
    var coachMode: CoachMode {
        didSet {
            guard coachMode != oldValue else { return }
            defaults.set(coachMode.rawValue, forKey: Key.coachMode)
        }
    }
    /// Reminder switches and times. Screens use the calls in `AppModel+Reminders`.
    var reminderSettings = ReminderSettings()
    /// The system's notification permission for NuMacro.
    var reminderPermission: ReminderPermission = .notDetermined

    // Food. Screens use the calls in `AppModel+Food`, never these values.
    /// Logged food by day key, oldest first, from `firstLoadedDay` on.
    var foodLog: [Int: [FoodEntry]] = [:]
    /// Goes up with every change to the log, so screens showing older days update too.
    var foodRevision = 0
    /// Favorites, scanned foods and custom foods.
    var savedFoods: [SavedFood] = []
    /// Goes up when the saved foods list is reloaded, so food list caches refresh.
    var savedFoodsRevision = 0
    /// nil until the bundled foods are loaded.
    var bundledSearch: FoodSearch?
    /// nil until the branded foods are loaded.
    var brandedSearch: BrandedSearch?
    /// True when the bundled food list couldn't be read, so Add food can say so and offer Try again.
    var foodLoadFailed = false
    @ObservationIgnored var ownFoodSearch = FoodSearch(foods: [])
    @ObservationIgnored var foodLoading: Task<FoodLoad, Never>?
    @ObservationIgnored var firstLoadedDay = 0
    /// The day each deleted entry was on, for undo.
    @ObservationIgnored var deletedEntryDays: [UUID: Int] = [:]
    @ObservationIgnored var loggedFoodIDsCache: LoggedFoodIDsCache?

    // Meal plan. Screens use the calls in `AppModel+MealPlan`, never these values.
    /// nil until the recipes are loaded, and when they can't be read.
    var mealPlanner: MealPlanner?
    var mealPlannerIsReady = false
    /// Goes up when a plan changes without its inputs changing, like a swap.
    var mealPlanRevision = 0
    /// Saved weeks read so far, by week key. Not observed, because a week is made while a screen reads it.
    @ObservationIgnored var mealWeeks: [Int: MealWeek] = [:]
    @ObservationIgnored var mealPlannerLoading: Task<MealPlanner?, Never>?

    // Caches. Not observed, because they hold derived values keyed by the revisions above.
    @ObservationIgnored var programCache: ProgramCache?
    @ObservationIgnored var targetCache: [TargetCacheKey: SetTarget] = [:]
    @ObservationIgnored var targetCacheRevision = -1
    @ObservationIgnored var muscleSummaryCache: MuscleSummaryCache?
    @ObservationIgnored var strengthLiftsCache: StrengthLiftsCache?
    @ObservationIgnored var weeklyCheckInCache: WeeklyCheckInCache?
    @ObservationIgnored var tipCache: TipCache?
    @ObservationIgnored var recentsCache: RecentsCache?
    @ObservationIgnored var favoritesCache: FavoritesCache?
    @ObservationIgnored var groceryCache: GroceryCache?
    @ObservationIgnored var oldDayCache: [Int: CachedFoodDay] = [:]
    /// Goes up when an older day is loaded or the log changes, so screens showing old days redraw.
    var oldDayRevision = 0
    /// The pending task that keeps the rest-timer notification in step.
    @ObservationIgnored var restNotificationTask: Task<Void, Never>?
    /// Serializes reminder switch and time changes so quick taps can't interleave.
    @ObservationIgnored var reminderChangeTask: Task<Void, Never>?

    @ObservationIgnored let health: any HealthProviding
    @ObservationIgnored let lookup: any BarcodeLookup
    @ObservationIgnored let describer: any MealDescribing
    @ObservationIgnored let scanReader: any DocumentTextReading
    @ObservationIgnored let scanExtractor: any ScanExtracting
    @ObservationIgnored let sharedStore: any SharedFoodStore
    @ObservationIgnored let scheduler: any ReminderScheduler
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored let defaults: UserDefaults
    @ObservationIgnored let calendar: Calendar
    @ObservationIgnored private let logger = Logger(subsystem: "com.upbeamtech.numacro", category: "app")

    /// Only for `AppModel` and its extensions.
    var context: ModelContext { container.mainContext }

    enum Key {
        static let healthConnected = "healthConnected"
        static let weightAnchor = "healthWeightAnchor"
        static let seenCheckInWeek = "seenCheckInWeek"
        static let sharedFoodsOptIn = "sharedFoodsOptIn"
        static let coachMode = "coachMode"
        static let reminders = "reminders"
        static let lastOpen = "lastOpen"
        static let restEndsAt = "restEndsAt"
        static let pendingRIR = "pendingRIRExerciseID"
        static let eventPlanKept = "eventPlanKeptKey"
        static let eventEndHandled = "eventEndHandledKey"
    }

    /// Scales also weigh luggage and pets, so values outside this range are not imported.
    private static let plausibleKg = 20.0...400.0
    /// Newest weigh-ins kept in memory. More than a year of daily weigh-ins.
    static let weightHistoryLimit = 500
    /// Newest finished workouts kept in memory.
    static let workoutHistoryLimit = 200

    /// Throws when saved data can't be read, so the app never starts over on top of it.
    /// With `loadsInBackground`, saved data is read after the first frame through `prepare()`.
    init(
        container: ModelContainer,
        health: any HealthProviding,
        lookup: any BarcodeLookup = OpenFoodFactsClient(),
        describer: any MealDescribing = MealDescriber(),
        scanReader: any DocumentTextReading = DocumentTextReader(),
        scanExtractor: any ScanExtracting = ScanExtractor(),
        sharedStore: any SharedFoodStore = CloudKitFoodStore(),
        scheduler: any ReminderScheduler = NotificationReminderScheduler(),
        defaults: UserDefaults = .standard,
        calendar: Calendar = .autoupdatingCurrent,
        now: Date = .now,
        loadsInBackground: Bool = false
    ) throws {
        self.container = container
        self.health = health
        self.lookup = lookup
        self.describer = describer
        self.scanReader = scanReader
        self.scanExtractor = scanExtractor
        self.sharedStore = sharedStore
        self.scheduler = scheduler
        self.defaults = defaults
        self.calendar = calendar
        sharedFoodsOptIn = defaults.bool(forKey: Key.sharedFoodsOptIn)
        coachMode = CoachMode(rawValue: defaults.string(forKey: Key.coachMode) ?? "") ?? .guided
        reminderSettings = ReminderSettings.load(from: defaults, key: Key.reminders)
        lessonCatalog = LessonCatalogLoader.load()
        if !health.isAvailable {
            healthStatus = .unavailable
        } else {
            healthStatus = defaults.bool(forKey: Key.healthConnected) ? .connected : .notConnected
        }
        seenCheckInWeek = defaults.object(forKey: Key.seenCheckInWeek) as? Int
        if let seconds = defaults.object(forKey: Key.restEndsAt) as? Double {
            restEndsAt = Date(timeIntervalSince1970: seconds)
        }
        pendingRIRExerciseID = defaults.string(forKey: Key.pendingRIR)
        isLoaded = false
        if !loadsInBackground {
            try reload()
            try reloadFood(now: now)
            isLoaded = true
        }
    }

    /// Loads saved data once, off the first frame. Safe to call again.
    func prepare() async {
        guard !isLoaded, !loadFailed else { return }
        do {
            try await loadSavedData()
        } catch {
            loadFailed = true
            logger.fault("Could not open saved data: \(error.localizedDescription)")
        }
    }

    /// Reads saved data after yielding, so the first frame can show before the work starts.
    func loadSavedData() async throws {
        guard !isLoaded else { return }
        await Task.yield()
        guard !isLoaded else { return }
        try reload()
        try reloadFood(now: .now)
        isLoaded = true
    }

    // MARK: Revisions

    /// Bumped by food list changes too, for caches that read saved foods.
    var foodCacheRevision: Int { foodRevision &+ savedFoodsRevision }

    /// One number for all saved-data caches that read profile, food and the meal plan.
    var cacheRevision: Int { dataRevision &+ foodCacheRevision &+ mealPlanRevision }

    /// Whole days as a stable cache key.
    func dayCacheKey(for date: Date) -> Int {
        Int(calendar.startOfDay(for: date).timeIntervalSince1970)
    }

    // MARK: Values for screens

    var currentWeightKg: Double? {
        TrendWeight.latest(from: samples, calendar: calendar)?.kg ?? profile?.startWeightKg
    }

    func targets(on today: Date = .now) -> Targets? {
        guard let profile, let currentWeightKg else { return nil }
        return Targets.make(
            profile: profile,
            weightKg: currentWeightKg,
            offsetKcal: latestAdjustment?.offsetKcal ?? 0,
            on: today,
            calendar: calendar
        )
    }

    /// Set once trend weight reaches the goal weight, until the user picks what comes next.
    func goalReached(on today: Date = .now) -> GoalReached? {
        guard let profile else { return nil }
        return GoalReached.check(profile: profile, samples: samples, today: today, calendar: calendar)
    }

    /// Daily targets if the user switched to Maintain today.
    func maintainTargets(on today: Date = .now) -> Targets? {
        guard let maintaining = maintainingProfile, let currentWeightKg else { return nil }
        return Targets.make(profile: maintaining, weightKg: currentWeightKg, on: today, calendar: calendar)
    }

    private var maintainingProfile: UserProfile? {
        guard var edited = profile else { return nil }
        edited.goal = .maintain
        edited.targetWeightKg = nil
        return edited
    }

    // MARK: Profile

    /// Saves the first profile, after the user accepted the Terms.
    func completeOnboarding(_ newProfile: UserProfile, termsVersion: String, now: Date = .now) throws {
        try commit({
            try context.delete(model: ProfileRecord.self)
            try context.delete(model: AdjustmentRecord.self)
            context.insert(try ProfileRecord(newProfile, termsVersion: termsVersion, now: now))
        }, reload: [.profile, .adjustments])
        setSeenCheckInWeek(nil)
        defaults.removeObject(forKey: OnboardingProgressStore.progressKey)
    }

    /// Saves profile edits. A new goal restarts the plan from today's weight.
    func updateProfile(_ edited: UserProfile, now: Date = .now) throws {
        guard let record = try context.fetch(FetchDescriptor<ProfileRecord>()).first else { return }
        var updated = edited
        let restarts = edited.goal != profile?.goal
        if restarts {
            updated.startDate = now
            updated.startWeightKg = currentWeightKg ?? edited.startWeightKg
            updated.keptGoingPastKg = nil
        }
        try commit({
            if restarts { try context.delete(model: AdjustmentRecord.self) }
            try record.update(updated, now: now)
        }, reload: restarts ? [.profile, .adjustments] : .profile)
        // Week numbers start again with the new plan.
        if restarts { setSeenCheckInWeek(nil) }
    }

    /// Holds the current weight from today. Like any goal change, this restarts the plan.
    func switchToMaintain(now: Date = .now) throws {
        guard let maintaining = maintainingProfile else { return }
        try updateProfile(maintaining, now: now)
    }

    /// Keeps the plan as it is and stops announcing this goal weight.
    func keepGoingPastGoal(now: Date = .now) throws {
        guard var edited = profile else { return }
        edited.keptGoingPastKg = edited.targetWeightKg
        try updateProfile(edited, now: now)
    }

    // MARK: Weigh-ins

    /// Saves a weigh-in here first, then to Apple Health when connected.
    func logWeight(kg: Double, date: Date = .now) async throws {
        try commit({ context.insert(WeightRecord(WeightSample(date: date, kg: kg))) }, reload: .weights)
        guard healthStatus == .connected else { return }
        do {
            let saved = try await health.saveWeight(kg: kg, date: date)
            guard healthStatus == .connected else { return }
            try apply(HealthWeightChanges(added: [saved], deletedUUIDs: []))
        } catch {
            // The weigh-in is safe in the app. Apple Health may not allow NuMacro to write.
            logger.error("Weigh-in not saved to Apple Health: \(error.localizedDescription)")
        }
    }

    /// Runs this week's check. Safe to call often: a finished week is never adjusted twice.
    @discardableResult
    func runWeeklyCheck(today: Date = .now) throws -> WeeklyAdjustment? {
        guard let profile else { return nil }
        let result = WeeklyCheck.run(
            profile: profile,
            samples: samples,
            currentOffsetKcal: latestAdjustment?.offsetKcal ?? 0,
            lastAdjustedWeekIndex: latestCheck?.weekIndex,
            intake: intakeDays(on: today),
            today: today,
            calendar: calendar
        )
        if result.reason.completesWeek {
            let week = WeeklyCheck.weekIndex(startDate: profile.startDate, today: today, calendar: calendar)
            try commit({ context.insert(AdjustmentRecord(result, weekIndex: week, now: today)) }, reload: .adjustments)
        }
        return result
    }

    /// Closes the check-in of the newest weekly check for good.
    func markCheckInSeen() {
        guard let latestCheck else { return }
        setSeenCheckInWeek(latestCheck.weekIndex)
    }

    private func setSeenCheckInWeek(_ week: Int?) {
        seenCheckInWeek = week
        if let week {
            defaults.set(week, forKey: Key.seenCheckInWeek)
        } else {
            defaults.removeObject(forKey: Key.seenCheckInWeek)
        }
    }

    // MARK: Apple Health

    /// Call at every launch, including background launches started by a new weigh-in.
    func start() async {
        guard healthStatus == .connected else { return }
        await health.startObservingWeight { [weak self] in await self?.syncWeights() }
        await syncWeights()
    }

    /// Shows Apple's permission sheet if needed, then starts syncing.
    func connectHealth() async throws {
        guard healthStatus != .unavailable else { return }
        try await health.requestAuthorization()
        guard await health.weightWriteAuthorized() else {
            healthStatus = .notConnected
            throw HealthConnectError.weightAccessOff
        }
        healthReadEmpty = false
        defaults.set(true, forKey: Key.healthConnected)
        healthStatus = .connected
        await start()
    }

    func syncWeights() async {
        guard healthStatus == .connected else { return }
        do {
            let changes = try await health.weightChanges(since: defaults.data(forKey: Key.weightAnchor))
            // Data may have been deleted while waiting.
            guard healthStatus == .connected else { return }
            try apply(changes)
            healthReadEmpty = changes.added.isEmpty && changes.deletedUUIDs.isEmpty
            // With read access off, Health returns only our own samples. Moving the anchor then would
            // skip older weigh-ins for good if access is turned on later.
            if !changes.deletedUUIDs.isEmpty || changes.added.contains(where: { !$0.isFromThisApp }) {
                defaults.set(changes.anchor, forKey: Key.weightAnchor)
            }
            logger.info("Health sync: \(changes.added.count) added, \(changes.deletedUUIDs.count) deleted")
        } catch {
            // Health is locked while the phone is locked. The next open syncs again.
            logger.error("Health sync failed: \(error.localizedDescription)")
        }
    }

    // MARK: Delete everything

    /// Removes all NuMacro data on this phone and disconnects Health. Samples in Apple Health stay there.
    func deleteAllData() async throws {
        try commit {
            try context.delete(model: ProfileRecord.self)
            try context.delete(model: WeightRecord.self)
            try context.delete(model: AdjustmentRecord.self)
            try context.delete(model: WorkoutRecord.self)
            try context.delete(model: SwapRecord.self)
            try context.delete(model: FoodEntryRecord.self)
            try context.delete(model: SavedFoodRecord.self)
            try context.delete(model: MealPlanRecord.self)
            try context.delete(model: GroceryCheckRecord.self)
            try context.delete(model: ScanRecord.self)
            try context.delete(model: LearningRecord.self)
        }
        forgetMealWeeks()
        forgetTips()
        forgetScans()
        forgetSharedFoods()
        forgetLearning()
        await forgetReminders()
        try reloadFood()
        setSeenCheckInWeek(nil)
        restNotificationTask?.cancel()
        restEndsAt = nil
        pendingRIRExerciseID = nil
        defaults.removeObject(forKey: Key.restEndsAt)
        defaults.removeObject(forKey: Key.pendingRIR)
        defaults.removeObject(forKey: Key.weightAnchor)
        defaults.removeObject(forKey: Key.healthConnected)
        defaults.removeObject(forKey: Key.eventPlanKept)
        defaults.removeObject(forKey: Key.eventEndHandled)
        defaults.removeObject(forKey: OnboardingProgressStore.progressKey)
        healthReadEmpty = false
        if healthStatus == .connected {
            healthStatus = .notConnected
            await health.stopObservingWeight()
        }
    }

    // MARK: Storage

    private func apply(_ changes: HealthWeightChanges) throws {
        guard !changes.added.isEmpty || !changes.deletedUUIDs.isEmpty else { return }
        try commit({
            let records = try context.fetch(FetchDescriptor<WeightRecord>())
            var known = Set(records.compactMap(\.healthKitUUID))
            var unlinked = records.filter { $0.healthKitUUID == nil }
            for weight in changes.added where Self.plausibleKg.contains(weight.kg) && !known.contains(weight.uuid) {
                known.insert(weight.uuid)
                // Our own weigh-in coming back from Health: link it instead of adding a copy.
                if weight.isFromThisApp, let match = unlinked.firstIndex(where: {
                    abs($0.date.timeIntervalSince(weight.date)) < 1 && abs($0.kg - weight.kg) < 0.001
                }) {
                    unlinked.remove(at: match).healthKitUUID = weight.uuid
                } else {
                    let sample = WeightSample(date: weight.date, kg: weight.kg, source: .healthKit)
                    context.insert(WeightRecord(sample, healthKitUUID: weight.uuid))
                }
            }
            let deleted = Set(changes.deletedUUIDs)
            for record in records {
                if let uuid = record.healthKitUUID, deleted.contains(uuid) { context.delete(record) }
            }
        }, reload: .weights)
    }

    /// Saves changes to anything except food, then reads back only what the change touched.
    func commit(_ changes: () throws -> Void, reload scope: ReloadScope = .all) throws {
        try save(changes)
        try reload(scope)
    }

    /// Makes the changes and saves them together, or undoes all of them.
    func save(_ changes: () throws -> Void) throws {
        do {
            try changes()
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func reload(_ scope: ReloadScope = .all) throws {
        guard !scope.isEmpty else { return }
        if scope.contains(.profile) {
            profile = try context.fetch(FetchDescriptor<ProfileRecord>()).first?.kit
        }
        if scope.contains(.weights) {
            var recent = FetchDescriptor<WeightRecord>(sortBy: [SortDescriptor(\.date, order: .reverse)])
            recent.fetchLimit = Self.weightHistoryLimit
            samples = try context.fetch(recent).reversed().map(\.kit)
        }
        if scope.contains(.adjustments) {
            var newest = FetchDescriptor<AdjustmentRecord>(sortBy: [SortDescriptor(\.weekIndex, order: .reverse)])
            newest.fetchLimit = 2
            let checks = try context.fetch(newest)
            latestAdjustment = checks.first?.kit
            latestCheck = checks.first.map {
                SavedCheck(
                    weekIndex: $0.weekIndex, checkedOn: $0.createdAt,
                    previousOffsetKcal: checks.count > 1 ? checks[1].offsetKcal : 0
                )
            }
        }
        if scope.contains(.workouts) {
            var latest = FetchDescriptor<WorkoutRecord>(
                predicate: #Predicate { $0.finishedAt != nil },
                sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
            )
            latest.fetchLimit = Self.workoutHistoryLimit
            workouts = try context.fetch(latest).reversed().map { try $0.workout }
            activeWorkout = try context.fetch(FetchDescriptor<WorkoutRecord>(
                predicate: #Predicate { $0.finishedAt == nil },
                sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
            )).first.map { try $0.workout }
        }
        if scope.contains(.swaps) {
            let swapRecords = try context.fetch(FetchDescriptor<SwapRecord>())
            swaps = Dictionary(swapRecords.map { ($0.exerciseID, $0.replacementID) }, uniquingKeysWith: { first, _ in first })
        }
        if scope.contains(.scans) { try reloadScans() }
        if scope.contains(.learning) { try reloadLearning() }
        dataRevision += 1
    }
}

/// Which saved values `reload` should read back.
struct ReloadScope: OptionSet {
    let rawValue: Int

    static let profile = ReloadScope(rawValue: 1 << 0)
    static let weights = ReloadScope(rawValue: 1 << 1)
    static let adjustments = ReloadScope(rawValue: 1 << 2)
    static let workouts = ReloadScope(rawValue: 1 << 3)
    static let swaps = ReloadScope(rawValue: 1 << 4)
    static let scans = ReloadScope(rawValue: 1 << 5)
    static let learning = ReloadScope(rawValue: 1 << 6)
    static let all: ReloadScope = [.profile, .weights, .adjustments, .workouts, .swaps, .scans, .learning]
}

/// A cache key of a data revision and a day.
struct CacheKey: Hashable {
    let revision: Int
    let dayKey: Int
    var extra: Int = 0

    init(revision: Int, dayKey: Int, extra: Int = 0) {
        self.revision = revision
        self.dayKey = dayKey
        self.extra = extra
    }
}

/// A target cache key: the revision, the day and the exact prescription.
struct TargetCacheKey: Hashable {
    let revision: Int
    let dayStart: Date
    let exerciseID: String
    let sets: Int
    let minReps: Int
    let maxReps: Int
    let targetRIR: Int?
    let restSeconds: Int

    init(revision: Int, today: Date, planned: PlannedExercise, calendar: Calendar) {
        self.revision = revision
        dayStart = calendar.startOfDay(for: today)
        exerciseID = planned.exerciseID
        sets = planned.prescription.sets
        minReps = planned.prescription.minReps
        maxReps = planned.prescription.maxReps
        targetRIR = planned.prescription.targetRIR
        restSeconds = planned.prescription.restSeconds
    }
}

struct ProgramCache {
    let profile: UserProfile
    let swaps: [String: String]
    let program: Program
}

struct MuscleSummaryCache {
    let key: CacheKey
    let value: WeeklyMuscleSummary?
}

struct StrengthLiftsCache {
    let key: CacheKey
    let value: [StrengthLift]
}

struct WeeklyCheckInCache {
    let key: CacheKey
    let value: WeeklyCheckIn?
}

struct TipCache {
    let key: CacheKey
    let value: Tip?
}

struct RecentsCache {
    let key: CacheKey
    let value: [RecentFood]
}

struct LoggedFoodIDsCache {
    let revision: Int
    let ids: Set<String>
}

struct FavoritesCache {
    let key: Int
    let value: [Food]
}

struct GroceryCache {
    let key: CacheKey
    let value: GroceryList
}

struct CachedFoodDay {
    let revision: Int
    let entries: [FoodEntry]
}
