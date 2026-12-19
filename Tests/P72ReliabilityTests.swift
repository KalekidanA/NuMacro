// Tests/P72ReliabilityTests.swift — edge cases from group D: Health denied, offline, empty data, unit switch mid-plan, extreme inputs, time-zone change and double-tap saves.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

/// A Health stand-in whose weight save waits until the test releases it, so a second tap can arrive while the first is still saving.
actor GatedHealth: HealthProviding {
    nonisolated let isAvailable = true
    private(set) var saveCount = 0
    private var gate: CheckedContinuation<Void, Never>?

    func requestAuthorization() async throws {}
    func weightWriteAuthorized() async -> Bool { true }
    func snapshot() async -> HealthSnapshot { HealthSnapshot() }
    func dailyActivity(days: Int, today: Date, calendar: Calendar) async throws -> [DailyActivity] { [] }

    func weightChanges(since anchor: Data?) async throws -> HealthWeightChanges {
        HealthWeightChanges(added: [], deletedUUIDs: [])
    }

    func saveWeight(kg: Double, date: Date) async throws -> HealthWeight {
        saveCount += 1
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            gate = continuation
        }
        return HealthWeight(uuid: "gated-\(saveCount)", date: date, kg: kg, isFromThisApp: true)
    }

    func canSaveWorkouts() async throws -> Bool { false }
    func saveWorkout(_ workout: HealthWorkout) async throws -> String { "workout" }
    func startObservingWeight(onChange: @escaping @Sendable () async -> Void) async {}
    func stopObservingWeight() async {}

    func releaseSave() {
        let current = gate
        gate = nil
        current?.resume()
    }
}

@MainActor
struct P72ReliabilityTests {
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

    private var profile: UserProfile {
        UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400), heightCm: 180,
            startWeightKg: 80, goal: .buildMuscle, unitSystem: .metric, startDate: start
        )
    }

    private func makeModel(
        health: FakeHealth = FakeHealth(),
        lookup: any BarcodeLookup = FakeBarcodeLookup(),
        now: Date? = nil
    ) throws -> AppModel {
        let model = try AppModel(
            container: container, health: health, lookup: lookup,
            defaults: defaults, calendar: calendar, now: now ?? start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: now ?? start)
        return model
    }

    // MARK: Health denied

    @Test func healthDeniedStaysNotConnectedAndExplainsHowToFixIt() async throws {
        let model = try makeModel(health: FakeHealth(weightWriteAuthorized: false))
        do {
            try await model.connectHealth()
            Issue.record("Expected denied Health access to throw")
        } catch {
            #expect(error as? AppModel.HealthConnectError == .weightAccessOff)
        }
        #expect(model.healthStatus == .notConnected)
        #expect(defaults.object(forKey: AppModel.Key.healthConnected) == nil)

        let viewModel = TodayViewModel(model: model, now: { self.start })
        await viewModel.connectHealth()
        #expect(model.healthStatus == .notConnected)
        #expect(viewModel.healthAccessDenied)
        #expect(viewModel.healthErrorMessage?.contains("Open Settings") == true)

        // Weigh-ins still save in the app while Health is off.
        let sheet = TodayViewModel(model: model, now: { self.start })
        sheet.prepareEntry()
        sheet.weightInput = "80"
        #expect(await sheet.logWeight())
        #expect(model.samples.count == 1)
    }

    // MARK: Offline

    @Test func offlineLookupDoesNotBlockSearchingOrLogging() async throws {
        let lookup = FakeBarcodeLookup()
        await lookup.enqueue(.fail)
        let model = try makeModel(lookup: lookup)

        // A barcode lookup without a connection passes the error on and saves nothing.
        do {
            _ = try await model.food(barcode: "012000161155")
            Issue.record("Expected the offline lookup to throw")
        } catch {
            #expect(error as? FakeBarcodeLookup.Failure == .offline)
        }
        #expect(model.savedFoods.isEmpty)

        // Own foods still search, and logging and quick add still work offline.
        let bar = Food(
            id: "custom:zyx-bar", name: "Zyxbar protein",
            per100g: Nutrients(kcal: 400, protein: 10, carbs: 60, fat: 12),
            portions: [FoodPortion(label: "bar", grams: 40)]
        )
        try model.saveFood(bar, now: start)
        #expect(model.searchFoods("zyx").map(\.id) == ["custom:zyx-bar"])
        try model.logFood(bar, amount: bar.defaultAmount, meal: .snack, on: start, now: start)
        try model.quickAdd(
            name: "Coffee", nutrients: Nutrients(kcal: 5, protein: 0, carbs: 1, fat: 0),
            meal: .breakfast, on: start, now: start
        )
        #expect(model.foodEntries(on: start).map(\.name) == ["Zyxbar protein", "Coffee"])
        #expect(model.foodTotals(on: start).kcal == 165)
    }

    // MARK: Empty data

    @Test func emptyAppHasCalmEmptyValuesAndClearsBackAfterDelete() async throws {
        let fresh = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults,
            calendar: calendar, now: start
        )
        #expect(fresh.profile == nil)
        #expect(fresh.currentWeightKg == nil)
        #expect(fresh.samples.isEmpty)
        #expect(fresh.workouts.isEmpty)
        #expect(fresh.activeWorkout == nil)
        #expect(fresh.scans.isEmpty)
        #expect(fresh.savedFoods.isEmpty)
        #expect(fresh.targets(on: start) == nil)
        #expect(fresh.program(on: start) == nil)
        #expect(fresh.foodEntries(on: start).isEmpty)
        #expect(fresh.foodTotals(on: start) == .zero)
        #expect(fresh.caloriesLeft(on: start, now: start) == nil)
        #expect(fresh.groceryList(from: start, now: start) == .empty)
        #expect(fresh.weeklyMuscleSummary(on: start) == nil)

        let model = try makeModel()
        let target = try #require(model.targets(on: start))
        #expect(model.samples.isEmpty)
        #expect(model.workouts.isEmpty)
        #expect(model.foodEntries(on: start).isEmpty)
        #expect(model.caloriesLeft(on: start, now: start) == target.calories)

        try await model.logWeight(kg: 79.5, date: start)
        try model.quickAdd(
            name: "Lunch", nutrients: Nutrients(kcal: 500, protein: 30, carbs: 50, fat: 20),
            meal: .lunch, on: start, now: start
        )
        try await model.deleteAllData()

        #expect(model.profile == nil)
        #expect(model.samples.isEmpty)
        #expect(model.foodEntries(on: start).isEmpty)
        #expect(model.foodTotals(on: start) == .zero)
        #expect(model.savedFoods.isEmpty)
        #expect(model.targets(on: start) == nil)
    }

    // MARK: Unit switch mid-plan

    @Test func switchingUnitsMidPlanKeepsThePlanAdjustmentAndDay() async throws {
        let model = try makeModel()
        try await model.logWeight(kg: 79, date: start)
        let checkDay = start.addingTimeInterval(8 * 86_400)
        try model.commit({
            model.context.insert(AdjustmentRecord(
                WeeklyAdjustment(offsetKcal: 90, reason: .progressingSlowly),
                weekIndex: 1, now: checkDay
            ))
        }, reload: .adjustments)
        let later = start.addingTimeInterval(10 * 86_400)
        let before = try #require(model.targets(on: later))
        let dayBefore = TodayViewModel.dayNumber(startDate: start, today: later, calendar: calendar)
        let revisionBefore = model.dataRevision

        var edited = try #require(model.profile)
        edited.unitSystem = .imperial
        try model.updateProfile(edited, now: later)

        #expect(model.profile?.unitSystem == .imperial)
        #expect(model.profile?.startDate == start)
        #expect(model.profile?.startWeightKg == 80)
        #expect(model.latestAdjustment == WeeklyAdjustment(offsetKcal: 90, reason: .progressingSlowly))
        #expect(model.targets(on: later) == before)
        #expect(TodayViewModel.dayNumber(startDate: start, today: later, calendar: calendar) == dayBefore)
        #expect(model.dataRevision > revisionBefore)

        // The switch and the plan stay saved after a relaunch.
        let reopened = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults,
            calendar: calendar, now: later
        )
        #expect(reopened.profile?.unitSystem == .imperial)
        #expect(reopened.profile?.startDate == start)
        #expect(reopened.latestAdjustment == WeeklyAdjustment(offsetKcal: 90, reason: .progressingSlowly))
        #expect(reopened.targets(on: later) == before)
    }

    // MARK: Extreme inputs

    @Test func extremeInputsAreRejectedWithAFriendlyMessage() async throws {
        let model = try makeModel()
        let viewModel = TodayViewModel(model: model, now: { self.start })
        let huge = String(repeating: "9", count: 40)
        for bad in ["0", "-5", "99999", "abc", huge] {
            viewModel.weightInput = bad
            #expect(await viewModel.logWeight() == false)
            let message = try #require(viewModel.errorMessage)
            #expect(message.contains("between 20 and 400 kg"))
            #expect(message.contains("for example"))
            #expect(!message.lowercased().contains("error"))
            #expect(!message.contains("\u{2014}"))
        }
        #expect(model.samples.isEmpty)

        // Onboarding names the unit and gives an example in that unit.
        var draft = OnboardingDraft(weightText: "900", unitSystem: .imperial)
        #expect(draft.problem(for: .aboutYou)
            == "Enter your weight in lb, for example 165.")
        draft.weightText = huge
        #expect(draft.problem(for: .aboutYou)
            == "Enter your weight in lb, for example 165.")

        // Portion and custom food fields reject impossible amounts with plain words.
        let egg = Food(
            id: "usda:egg", name: "Egg, boiled",
            per100g: Nutrients(kcal: 143, protein: 12, carbs: 1, fat: 10),
            portions: [FoodPortion(label: "large", grams: 50)]
        )
        var portion = PortionDraft(food: egg)
        portion.quantityText = "0"
        #expect(portion.problem == "Enter an amount over 0.")
        portion.quantityText = "100000"
        #expect(portion.problem == "Enter an amount up to 5,000 g.")

        var custom = CustomFoodDraft(name: "Bar", servingGrams: "30", calories: "9000")
        #expect(custom.problem == "Enter calories from 0 to 5,000.")
        custom.calories = "150"
        custom.protein = "600"
        #expect(custom.problem == "Enter protein from 0 to 500 g.")
    }

    // MARK: Time-zone change

    @Test func timeZoneChangeKeepsTheRightToday() async throws {
        let original = NSTimeZone.default
        defer { NSTimeZone.default = original }

        var gmt = Calendar(identifier: .gregorian)
        gmt.timeZone = .gmt
        let planStart = try #require(gmt.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 10)))
        // 15:30 UTC is still Jan 1 in GMT, but already Jan 2 in Tokyo (00:30).
        let now = try #require(gmt.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 15, minute: 30)))

        NSTimeZone.default = try #require(TimeZone(identifier: "GMT"))
        let model = try AppModel(
            container: container, health: FakeHealth(), defaults: defaults,
            calendar: .autoupdatingCurrent, now: now
        )
        var planProfile = profile
        planProfile.startDate = planStart
        try model.completeOnboarding(planProfile, termsVersion: "1.0", now: planStart)
        try await model.logWeight(kg: 80, date: planStart)
        try model.quickAdd(
            name: "Breakfast", nutrients: Nutrients(kcal: 300, protein: 20, carbs: 30, fat: 10),
            meal: .breakfast, on: now, now: now
        )
        let viewModel = TodayViewModel(model: model, now: { now }, calendar: .autoupdatingCurrent)
        #expect(viewModel.dayNumber == 1)
        #expect(viewModel.hasWeighedInToday)
        #expect(model.foodTotals(on: now).kcal == 300)

        // Travel east while the app stays open: the same instant is now Jan 2 in Tokyo.
        NSTimeZone.default = try #require(TimeZone(identifier: "Asia/Tokyo"))
        viewModel.refreshDay()
        #expect(viewModel.dayNumber == 2)
        #expect(!viewModel.hasWeighedInToday)
        #expect(viewModel.primaryAction == .weighIn)
        #expect(model.foodTotals(on: now).kcal == 0)

        // Food logged now goes on the new local day, not the old one.
        try model.quickAdd(
            name: "Lunch", nutrients: Nutrients(kcal: 400, protein: 30, carbs: 40, fat: 12),
            meal: .lunch, on: now, now: now
        )
        #expect(model.foodTotals(on: now).kcal == 400)
    }

    // MARK: Double-tap saves once

    @Test func doubleTapWeightSaveLogsOnce() async throws {
        let health = GatedHealth()
        let model = try AppModel(
            container: container, health: health, defaults: defaults,
            calendar: calendar, now: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        try await model.connectHealth()
        #expect(model.healthStatus == .connected)

        let viewModel = TodayViewModel(model: model, now: { self.start })
        viewModel.prepareEntry()
        viewModel.weightInput = "79.5"

        let first = Task { await viewModel.logWeight() }
        while (await health.saveCount) == 0 { await Task.yield() }
        #expect(viewModel.isSaving)
        #expect(model.samples.count == 1)

        // The second tap arrives while the first save is still running.
        #expect(await viewModel.logWeight() == false)
        await health.releaseSave()
        #expect(await first.value == true)
        #expect(model.samples.count == 1)
        #expect(await health.saveCount == 1)
        #expect(!viewModel.isSaving)
    }

    @Test func doubleTapOneTapFoodLogsOnce() throws {
        let model = try makeModel()
        let egg = Food(
            id: "usda:egg", name: "Egg, boiled",
            per100g: Nutrients(kcal: 143, protein: 12, carbs: 1, fat: 10),
            portions: [FoodPortion(label: "large", grams: 50)]
        )
        let viewModel = AddFoodViewModel(model: model, day: start, meal: .lunch, now: { self.start })
        let amount = FoodAmount(quantity: 2, portion: egg.portions[0])

        #expect(viewModel.quickLog(egg, amount: amount))
        #expect(!viewModel.quickLog(egg, amount: amount))
        #expect(model.foodEntries(on: start).count == 1)
    }
}
