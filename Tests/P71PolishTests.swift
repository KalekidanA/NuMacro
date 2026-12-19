// Tests/P71PolishTests.swift — onboarding resume and skip, scan highlights and future dates, reminder ordering, progress selection and delete-all cleanup.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
final class GatedReminderScheduler: ReminderScheduler {
    var permissionState: ReminderPermission = .notDetermined
    private(set) var requestGate: CheckedContinuation<ReminderPermission, Never>?
    private(set) var pendingIDs: Set<String> = []
    private(set) var scheduledIDs: [String] = []

    func permission() async -> ReminderPermission {
        permissionState
    }

    func requestPermission() async -> ReminderPermission {
        let result = await withCheckedContinuation { (continuation: CheckedContinuation<ReminderPermission, Never>) in
            requestGate = continuation
        }
        permissionState = result
        return result
    }

    func schedule(_ requests: [ReminderRequest]) async {
        for request in requests {
            scheduledIDs.append(request.id)
            pendingIDs.insert(request.id)
        }
    }

    func cancel(ids: [String]) async {
        pendingIDs.subtract(ids)
    }

    /// Answers the pending permission question.
    func release(_ permission: ReminderPermission) {
        let gate = requestGate
        requestGate = nil
        gate?.resume(returning: permission)
    }
}

@MainActor
struct P71PolishTests {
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
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180, startWeightKg: 80, goal: .buildMuscle, startDate: start
        )
    }

    // MARK: D01: onboarding resume and skip

    @Test func onboardingProgressSavesAndRestoresTheDraftAndStep() throws {
        let store = OnboardingProgressStore(defaults: defaults)
        #expect(store.load() == nil)

        var draft = OnboardingDraft(
            goal: .loseFat, pace: .faster, targetWeightText: "70",
            sex: .female, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightFeetText: "5", heightInchesText: "7", weightText: "150",
            bodyFatText: "26", bodyFatSource: .selfEstimate,
            lifestyle: .moderate, experience: .returning, trainingDaysPerWeek: 5,
            sessionMinutes: 45, equipment: .homeDumbbells,
            injuries: [.knee], doctorLimits: DoctorLimits(maxCalories: 2_100, sodiumLimitMg: 2_000),
            doctorMaxCaloriesText: "2100", doctorSodiumText: "2000",
            dietTags: [.vegetarian], allergens: [.peanut], likedFoods: ["Oats", "Tofu"],
            isAdult: true, unitSystem: .imperial
        )
        draft.name = "Sam"
        draft.hasEvent = true
        draft.eventName = "Beach trip"
        draft.eventDate = Date(timeIntervalSince1970: 1_800_000_000)

        store.save(draft: draft, step: .training)
        let restored = try #require(store.load())
        #expect(restored.step == .training)
        #expect(restored.draft == draft)
        // Parsed values survive the round trip, including exact metric values behind the shown text.
        #expect(restored.draft.weightKg == draft.weightKg)
        #expect(restored.draft.heightCm == draft.heightCm)

        store.clear()
        #expect(store.load() == nil)
    }

    @Test func invalidSavedOnboardingProgressIsIgnored() {
        defaults.set(Data("not json".utf8), forKey: OnboardingProgressStore.progressKey)
        let store = OnboardingProgressStore(defaults: defaults)
        #expect(store.load() == nil)
    }

    @Test func stepsWithDefaultsCanBeSkipped() {
        #expect(OnboardingStep.health.canSkip)
        #expect(OnboardingStep.training.canSkip)
        #expect(OnboardingStep.limits.canSkip)
        #expect(OnboardingStep.food.canSkip)
        #expect(!OnboardingStep.goal.canSkip)
        #expect(!OnboardingStep.aboutYou.canSkip)
        #expect(!OnboardingStep.agreement.canSkip)
        #expect(!OnboardingStep.summary.canSkip)
    }

    @Test func finishingOnboardingClearsSavedProgress() throws {
        let store = OnboardingProgressStore(defaults: defaults)
        store.save(draft: OnboardingDraft(goal: .maintain), step: .food)
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        #expect(store.load() == nil)
    }

    // MARK: D10: delete all data clears remaining keys

    @Test func deleteAllDataClearsEventSharedFoodAndOnboardingKeys() async throws {
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        defaults.set("event", forKey: "eventPlanKeptKey")
        defaults.set("event", forKey: "eventEndHandledKey")
        defaults.set(true, forKey: SharedFoodPrompt.askedKey)
        OnboardingProgressStore(defaults: defaults).save(draft: OnboardingDraft(goal: .maintain), step: .goal)

        try await model.deleteAllData()

        #expect(defaults.object(forKey: "eventPlanKeptKey") == nil)
        #expect(defaults.object(forKey: "eventEndHandledKey") == nil)
        #expect(defaults.object(forKey: SharedFoodPrompt.askedKey) == nil)
        #expect(defaults.object(forKey: OnboardingProgressStore.progressKey) == nil)
    }

    // MARK: D11: reminders run in order

    @Test func rapidReminderOffAfterOnEndsOffWithNothingScheduled() async throws {
        let scheduler = GatedReminderScheduler()
        let model = try AppModel(
            container: container, health: FakeHealth(), scheduler: scheduler,
            defaults: defaults, calendar: calendar, now: start
        )
        let turningOn = Task { await model.setReminder(.dinner, enabled: true, now: start) }
        while scheduler.requestGate == nil { await Task.yield() }
        let turningOff = Task { await model.setReminder(.dinner, enabled: false, now: start) }
        await Task.yield()
        // The off change waits behind the permission question, so the switch is still off.
        #expect(!model.reminderSettings.dinner.enabled)

        scheduler.release(.allowed)
        let onResult = await turningOn.value
        let offResult = await turningOff.value
        #expect(onResult)
        #expect(offResult)
        #expect(!model.reminderSettings.dinner.enabled)
        #expect(!scheduler.pendingIDs.contains("reminder.dinner"))
    }

    // MARK: C12, D16: scans cancel reading, future dates and highlighted fields

    @Test func confirmScreenHighlightsWorkedOutAndUnreadableFields() {
        let checked = ScanDraft(weightKg: 80, bodyFatPercent: 20, workedOut: [.bodyFatPercent])
        let status = ScanFieldStatus(checked: checked, dropped: [.restingEnergy])
        #expect(status.outOfRange == [.restingEnergy])
        #expect(status.highlighted == [.bodyFatPercent, .restingEnergy])
        #expect(ScanText.fieldsToCheck(workedOut: [], outOfRange: []) == [])
    }

    @Test func farFutureReportDateSavesAsNow() throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let morning = try #require(utc.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 9)))
        let nextYear = try #require(utc.date(from: DateComponents(year: 2027, month: 1, day: 5, hour: 12)))
        #expect(ScanText.saveDate(reportDate: nextYear, now: morning, calendar: utc) == morning)
    }

    // MARK: Progress: tapping a point shows its value and date

    @Test func chartSelectionFindsNearestLoggedPointWithDate() throws {
        let points = [
            ThreePathPoint(week: 0, noChangeKg: 80, yourPaceKg: 80, fullPlanKg: 80),
            ThreePathPoint(week: 1, noChangeKg: 80, yourPaceKg: 79.6, fullPlanKg: 79.5),
            ThreePathPoint(week: 2, noChangeKg: 80, yourPaceKg: 79.2, fullPlanKg: 79)
        ]
        let weighInDate = Date(timeIntervalSince1970: 1_767_268_800 + 6 * 86_400)
        let logged = [LoggedWeightPoint(id: 0, week: 0.85, kg: 79.7, date: weighInDate)]

        let tappedLogged = try #require(
            ChartSelection.make(selectedWeek: 0.85, points: points, logged: logged)
        )
        #expect(tappedLogged.loggedKg == 79.7)
        #expect(tappedLogged.loggedDate == weighInDate)

        let tappedLine = try #require(
            ChartSelection.make(selectedWeek: 2.0, points: points, logged: logged)
        )
        #expect(tappedLine.loggedKg == nil)
        #expect(tappedLine.week == 2)
        #expect(tappedLine.yourPaceKg == 79.2)
        #expect(tappedLine.fullPlanKg == 79)
        #expect(tappedLine.noChangeKg == 80)

        #expect(ChartSelection.make(selectedWeek: nil, points: points, logged: logged) == nil)
    }

    @Test func chartLoggedPointsCarryTheirDates() async throws {
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        let weighIn = start.addingTimeInterval(3 * 86_400)
        try await model.logWeight(kg: 79.8, date: weighIn)
        let data = try #require(ProgressChartData.make(model: model, now: start.addingTimeInterval(4 * 86_400)))
        #expect(data.logged.count == 1)
        #expect(data.logged.first?.date == weighIn)
        #expect(data.logged.first?.kg == 79.8)
    }

    @Test func chartDataUsesTheModelCalendar() async throws {
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        // 2026-01-01 23:30 UTC is already 2026-01-02 in Tokyo; the UTC model keeps it on day 1.
        let lateNight = try #require(
            calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 23, minute: 30))
        )
        try await model.logWeight(kg: 80, date: lateNight)
        let now = start.addingTimeInterval(86_400)
        let data = try #require(ProgressChartData.make(model: model, now: now))
        let point = try #require(data.logged.first)
        #expect(abs(point.week - 0) < 0.001)
    }

    // MARK: Settings: changes apply at once

    @Test func switchingUnitsKeepsThePlanAndUpdatesTheProfile() throws {
        let model = try AppModel(container: container, health: FakeHealth(), defaults: defaults, calendar: calendar)
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
        let revisionBefore = model.dataRevision
        var edited = try #require(model.profile)
        edited.unitSystem = .imperial
        try model.updateProfile(edited, now: start.addingTimeInterval(5 * 86_400))
        #expect(model.profile?.unitSystem == .imperial)
        #expect(model.profile?.startDate == start)
        #expect(model.dataRevision > revisionBefore)
    }
}
