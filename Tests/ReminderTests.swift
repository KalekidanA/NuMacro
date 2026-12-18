// Tests/ReminderTests.swift — reminder permissions, scheduling, nudges, scene hooks and texts.
import Foundation
import NuMacroKit
import SwiftData
import Testing
@testable import NuMacro

@MainActor
final class FakeReminderScheduler: ReminderScheduler {
    var permissionState: ReminderPermission = .notDetermined
    var permissionRequestResult: ReminderPermission = .allowed
    private(set) var permissionChecks = 0
    private(set) var permissionRequests = 0
    private(set) var scheduled: [ReminderRequest] = []
    private(set) var cancelledIDs: [[String]] = []
    private(set) var pendingIDs: Set<String> = []

    func permission() async -> ReminderPermission {
        permissionChecks += 1
        return permissionState
    }

    func requestPermission() async -> ReminderPermission {
        permissionRequests += 1
        permissionState = permissionRequestResult
        return permissionState
    }

    func schedule(_ requests: [ReminderRequest]) async {
        for request in requests {
            scheduled.append(request)
            pendingIDs.insert(request.id)
        }
    }

    func cancel(ids: [String]) async {
        cancelledIDs.append(ids)
        pendingIDs.subtract(ids)
    }

    func clearScheduledLog() {
        scheduled = []
    }
}

@MainActor
struct ReminderTests {
    private let container: ModelContainer
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let start = Date(timeIntervalSince1970: 1_767_268_800) // 2026-01-01 12:00 UTC
    private let day: Double = 86_400

    init() throws {
        container = try AppSchema.makeContainer(inMemory: true)
        defaults = try #require(UserDefaults(suiteName: "tests-\(UUID().uuidString)"))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        calendar = utc
    }

    private func makeModel(scheduler: FakeReminderScheduler) throws -> AppModel {
        try AppModel(
            container: container, health: FakeHealth(), scheduler: scheduler,
            defaults: defaults, calendar: calendar, now: start
        )
    }

    private func relaunch(scheduler: FakeReminderScheduler) throws -> AppModel {
        try AppModel(
            container: container, health: FakeHealth(), scheduler: scheduler,
            defaults: defaults, calendar: calendar, now: start
        )
    }

    private func onboard(_ model: AppModel, trainingDays: Int = 3) throws {
        let profile = UserProfile(
            sex: .male, birthDate: Date(timeIntervalSince1970: 820_454_400),
            heightCm: 180, startWeightKg: 80, goal: .buildMuscle,
            trainingDaysPerWeek: trainingDays, startDate: start
        )
        try model.completeOnboarding(profile, termsVersion: "1.0", now: start)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) throws -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return try #require(calendar.date(from: components))
    }

    // MARK: Permission

    @Test func noPermissionAskedUntilAReminderIsSwitchedOn() async throws {
        let scheduler = FakeReminderScheduler()
        let model = try makeModel(scheduler: scheduler)
        try onboard(model)

        #expect(!model.reminderSettings.hasAnyEnabled)
        await model.refreshReminderPermission()
        await model.appDidEnterBackground(now: start)
        await model.appDidBecomeActive(now: start)
        _ = await model.setReminder(.weighIn, enabled: false, now: start)
        #expect(scheduler.permissionRequests == 0)
        #expect(scheduler.scheduled.isEmpty)

        scheduler.permissionRequestResult = .allowed
        let ok = await model.setReminder(.weighIn, enabled: true, now: start)
        #expect(ok)
        #expect(scheduler.permissionRequests == 1)
        #expect(model.reminderPermission == .allowed)

        // A second reminder doesn't ask again.
        _ = await model.setReminder(.lunch, enabled: true, now: start)
        #expect(scheduler.permissionRequests == 1)
    }

    @Test func deniedPermissionKeepsReminderOffAndSchedulesNothing() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .notDetermined
        scheduler.permissionRequestResult = .denied
        let model = try makeModel(scheduler: scheduler)

        let ok = await model.setReminder(.weighIn, enabled: true, now: start)
        #expect(!ok)
        #expect(scheduler.permissionRequests == 1)
        #expect(model.reminderPermission == .denied)
        #expect(!model.reminderSettings.weighIn.enabled)
        #expect(scheduler.scheduled.isEmpty)

        // Already denied: no second question.
        let again = await model.setReminder(.breakfast, enabled: true, now: start)
        #expect(!again)
        #expect(scheduler.permissionRequests == 1)
        #expect(!model.reminderSettings.breakfast.enabled)
    }

    // MARK: User reminders

    @Test func switchingOnSchedulesTheRightTextAndTime() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)

        let ok = await model.setReminder(.weighIn, enabled: true, now: start)
        #expect(ok)
        let request = try #require(scheduler.scheduled.last)
        #expect(request.id == "reminder.weighIn")
        #expect(request.title == ReminderText.weighInTitle)
        #expect(request.body == ReminderText.weighInBody)
        #expect(request.trigger == .daily(hour: 7, minute: 30))
    }

    @Test func settingsAndTimesSaveAndSurviveRelaunch() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        _ = await model.setReminder(.breakfast, enabled: true, now: start)
        await model.setReminderTime(.breakfast, time: ReminderTime(hour: 6, minute: 45), now: start)
        #expect(scheduler.scheduled.last?.trigger == .daily(hour: 6, minute: 45))

        let reopened = try relaunch(scheduler: FakeReminderScheduler())
        #expect(reopened.reminderSettings.breakfast.enabled)
        #expect(reopened.reminderSettings.breakfast.time == ReminderTime(hour: 6, minute: 45))
        #expect(!reopened.reminderSettings.dinner.enabled)

        // Switching off cancels its notification.
        let offScheduler = FakeReminderScheduler()
        offScheduler.permissionState = .allowed
        let second = try relaunch(scheduler: offScheduler)
        _ = await second.setReminder(.breakfast, enabled: false, now: start)
        #expect(offScheduler.cancelledIDs.contains(["reminder.breakfast"]))
        #expect(!second.reminderSettings.breakfast.enabled)
        #expect(!(try relaunch(scheduler: FakeReminderScheduler()).reminderSettings.breakfast.enabled))
    }

    @Test func changingTimeWhileOffSchedulesNothing() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        await model.setReminderTime(.dinner, time: ReminderTime(hour: 19, minute: 15), now: start)
        #expect(scheduler.scheduled.isEmpty)
        #expect(model.reminderSettings.dinner.time == ReminderTime(hour: 19, minute: 15))
    }

    @Test func workoutReminderUsesOnlyThePlansDays() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        try onboard(model, trainingDays: 3)
        #expect(model.workoutWeekdays == [2, 4, 6])

        _ = await model.setReminder(.workout, enabled: true, now: start)
        let requests = scheduler.scheduled.filter { $0.id.hasPrefix("reminder.workout.") }
        #expect(requests.map(\.id) == [
            "reminder.workout.2", "reminder.workout.4", "reminder.workout.6"
        ])
        #expect(requests.map(\.trigger) == [
            .weekly(weekday: 2, hour: 17, minute: 30),
            .weekly(weekday: 4, hour: 17, minute: 30),
            .weekly(weekday: 6, hour: 17, minute: 30)
        ])

        // A new number of training days updates the reminder when the app next goes to the background.
        var edited = try #require(model.profile)
        edited.trainingDaysPerWeek = 4
        try model.updateProfile(edited, now: start)
        scheduler.clearScheduledLog()
        await model.appDidEnterBackground(now: start)
        let updated = scheduler.scheduled.filter { $0.id.hasPrefix("reminder.workout.") }
        #expect(updated.map(\.trigger) == [
            .weekly(weekday: 2, hour: 17, minute: 30),
            .weekly(weekday: 3, hour: 17, minute: 30),
            .weekly(weekday: 5, hour: 17, minute: 30),
            .weekly(weekday: 6, hour: 17, minute: 30)
        ])
    }

    // MARK: Nudges and scene phase

    @Test func backgroundSchedulesThreeNudgesAndOpeningCancelsThem() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        try onboard(model)

        await model.appDidEnterBackground(now: start)
        let nudges = scheduler.scheduled.filter { ReminderCatalog.nudgeIDs.contains($0.id) }
        #expect(nudges.count == 3)
        #expect(nudges.map(\.trigger) == [
            .once(date: try date(2026, 1, 4, 10, 0)),
            .once(date: try date(2026, 1, 11, 10, 0)),
            .once(date: try date(2026, 1, 31, 10, 0))
        ])
        #expect(nudges.allSatisfy { $0.title == ReminderText.nudgeTitle })
        #expect(ReminderCatalog.nudgeIDs.allSatisfy { scheduler.pendingIDs.contains($0) })

        // Opening the app cancels every pending nudge.
        let openedAt = start.addingTimeInterval(day)
        await model.appDidBecomeActive(now: openedAt)
        #expect(ReminderCatalog.nudgeIDs.allSatisfy { !scheduler.pendingIDs.contains($0) })
        #expect(scheduler.cancelledIDs.contains(ReminderCatalog.nudgeIDs))
        #expect(defaults.object(forKey: "lastOpen") as? Date == openedAt)

        // Going to the background again sets them again from now.
        scheduler.clearScheduledLog()
        await model.appDidEnterBackground(now: openedAt)
        let again = scheduler.scheduled.filter { ReminderCatalog.nudgeIDs.contains($0.id) }
        #expect(again.map(\.trigger) == [
            .once(date: try date(2026, 1, 5, 10, 0)),
            .once(date: try date(2026, 1, 12, 10, 0)),
            .once(date: try date(2026, 2, 1, 10, 0))
        ])
    }

    @Test func dailyReminderSkipsEveryNudgeSoOnlyOneNotificationArrives() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        try onboard(model)
        _ = await model.setReminder(.weighIn, enabled: true, now: start)
        scheduler.clearScheduledLog()

        // A daily weigh-in reminder already fills every day, so no nudge is scheduled.
        await model.appDidEnterBackground(now: start)
        let nudges = scheduler.scheduled.filter { ReminderCatalog.nudgeIDs.contains($0.id) }
        #expect(nudges.isEmpty)
        #expect(scheduler.scheduled.contains { $0.id == "reminder.weighIn" })
        #expect(scheduler.pendingIDs.contains("reminder.weighIn"))
    }

    @Test func nudgeMovesOffAWorkoutDayReminder() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        try onboard(model, trainingDays: 1)

        // Friday 2026-01-02 12:00 UTC. One training day means Mondays only (17:30),
        // which fills Jan 5 and Jan 12, the 3-day and 10-day nudge days.
        let friday = try date(2026, 1, 2, 12, 0)
        _ = await model.setReminder(.workout, enabled: true, now: friday)
        scheduler.clearScheduledLog()
        await model.appDidEnterBackground(now: friday)

        let nudges = scheduler.scheduled.filter { ReminderCatalog.nudgeIDs.contains($0.id) }
        let expected: [ReminderRequest.Trigger] = [
            .once(date: try date(2026, 1, 6, 10, 0)),
            .once(date: try date(2026, 1, 13, 10, 0)),
            .once(date: try date(2026, 2, 1, 10, 0))
        ]
        #expect(nudges.map(\.trigger) == expected)
        #expect(scheduler.pendingIDs.contains("reminder.workout.2"))
        #expect(!scheduler.pendingIDs.contains("reminder.workout.3"))
    }

    @Test func openingCancelsAllNudgesAndNothingIsLeftAfterThirtyDays() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        try onboard(model)

        await model.appDidBecomeActive(now: start)
        #expect(scheduler.pendingIDs.isEmpty)
        #expect(scheduler.scheduled.isEmpty)

        await model.appDidEnterBackground(now: start)
        #expect(scheduler.pendingIDs.count == 3)
        let triggers = scheduler.scheduled.map(\.trigger)
        let latest = try date(2026, 1, 31, 10, 0)
        #expect(triggers.filter { $0 == .once(date: latest) }.count == 1)
        for trigger in triggers {
            if case .once(let date) = trigger {
                #expect(date <= latest)
            }
        }
    }

    // MARK: Delete all data

    @Test func deleteAllDataCancelsEverythingAndTurnsRemindersOff() async throws {
        let scheduler = FakeReminderScheduler()
        scheduler.permissionState = .allowed
        let model = try makeModel(scheduler: scheduler)
        try onboard(model)
        _ = await model.setReminder(.dinner, enabled: true, now: start)
        await model.appDidEnterBackground(now: start)
        #expect(scheduler.pendingIDs.contains("reminder.dinner"))
        #expect(!scheduler.pendingIDs.isEmpty)

        try await model.deleteAllData()

        #expect(scheduler.pendingIDs.isEmpty)
        #expect(scheduler.cancelledIDs.contains(ReminderCatalog.allIDs))
        #expect(model.reminderSettings == ReminderSettings())
        #expect(!model.reminderSettings.hasAnyEnabled)
        #expect(defaults.data(forKey: "reminders") == nil)
        #expect(defaults.object(forKey: "lastOpen") == nil)

        let reopened = try relaunch(scheduler: FakeReminderScheduler())
        #expect(reopened.reminderSettings == ReminderSettings())
    }

    // MARK: Copy

    @Test func reminderTextsFollowTheVoiceRules() {
        let banned = ["miss", "streak", "don't give up", "hurry", "last chance", "—", "–"]
        let lines = ReminderText.allLines
        #expect(!lines.isEmpty)
        for line in lines {
            #expect(!line.isEmpty)
            let lower = line.lowercased()
            for word in banned {
                #expect(!lower.contains(word), "\(word) in \(line)")
            }
        }
    }
}
