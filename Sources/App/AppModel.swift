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

    struct SavedCheck: Equatable {
        let weekIndex: Int
        let checkedOn: Date
        let previousOffsetKcal: Int
    }

    /// nil until onboarding is finished.
    private(set) var profile: UserProfile?
    /// Every weigh-in, oldest first.
    private(set) var samples: [WeightSample] = []
    /// The newest finished weekly check.
    private(set) var latestAdjustment: WeeklyAdjustment?
    /// When that check ran, and what it started from.
    private(set) var latestCheck: SavedCheck?
    /// Week index of the last check-in the user closed.
    private(set) var seenCheckInWeek: Int?
    private(set) var healthStatus: HealthStatus
    /// Finished workouts, oldest first.
    private(set) var workouts: [Workout] = []
    /// The workout that is running, if any.
    private(set) var activeWorkout: Workout?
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
    /// nil until the bundled foods are loaded.
    var bundledSearch: FoodSearch?
    /// nil until the branded foods are loaded.
    var brandedSearch: BrandedSearch?
    @ObservationIgnored var ownFoodSearch = FoodSearch(foods: [])
    @ObservationIgnored var foodLoading: Task<FoodLoad, Never>?
    @ObservationIgnored var firstLoadedDay = 0
    /// The day each deleted entry was on, for undo.
    @ObservationIgnored var deletedEntryDays: [UUID: Int] = [:]

    // Meal plan. Screens use the calls in `AppModel+MealPlan`, never these values.
    /// nil until the recipes are loaded, and when they can't be read.
    var mealPlanner: MealPlanner?
    var mealPlannerIsReady = false
    /// Goes up when a plan changes without its inputs changing, like a swap.
    var mealPlanRevision = 0
    /// Saved weeks read so far, by week key. Not observed, because a week is made while a screen reads it.
    @ObservationIgnored var mealWeeks: [Int: MealWeek] = [:]
    @ObservationIgnored var mealPlannerLoading: Task<MealPlanner?, Never>?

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
    }

    /// Scales also weigh luggage and pets, so values outside this range are not imported.
    private static let plausibleKg = 20.0...400.0

    /// Throws when saved data can't be read, so the app never starts over on top of it.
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
        calendar: Calendar = .current,
        now: Date = .now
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
        try reload()
        try reloadFood(now: now)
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
        try commit {
            try context.delete(model: ProfileRecord.self)
            try context.delete(model: AdjustmentRecord.self)
            context.insert(try ProfileRecord(newProfile, termsVersion: termsVersion, now: now))
        }
        setSeenCheckInWeek(nil)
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
        try commit {
            if restarts { try context.delete(model: AdjustmentRecord.self) }
            try record.update(updated, now: now)
        }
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
        try commit { context.insert(WeightRecord(WeightSample(date: date, kg: kg))) }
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
            try commit { context.insert(AdjustmentRecord(result, weekIndex: week, now: today)) }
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
        defaults.removeObject(forKey: Key.weightAnchor)
        defaults.removeObject(forKey: Key.healthConnected)
        if healthStatus == .connected {
            healthStatus = .notConnected
            await health.stopObservingWeight()
        }
    }

    // MARK: Storage

    private func apply(_ changes: HealthWeightChanges) throws {
        guard !changes.added.isEmpty || !changes.deletedUUIDs.isEmpty else { return }
        try commit {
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
        }
    }

    /// Saves changes to anything except food, then reads it again.
    func commit(_ changes: () throws -> Void) throws {
        try save(changes)
        try reload()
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

    private func reload() throws {
        profile = try context.fetch(FetchDescriptor<ProfileRecord>()).first?.kit
        samples = try context.fetch(FetchDescriptor<WeightRecord>(sortBy: [SortDescriptor(\.date)])).map(\.kit)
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
        let saved = try context.fetch(FetchDescriptor<WorkoutRecord>(sortBy: [SortDescriptor(\.startedAt)])).map { try $0.workout }
        workouts = saved.filter { $0.finishedAt != nil }
        activeWorkout = saved.first { $0.finishedAt == nil }
        let swapRecords = try context.fetch(FetchDescriptor<SwapRecord>())
        swaps = Dictionary(swapRecords.map { ($0.exerciseID, $0.replacementID) }, uniquingKeysWith: { first, _ in first })
        try reloadScans()
        try reloadLearning()
    }
}
