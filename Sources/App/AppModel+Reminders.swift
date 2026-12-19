// Sources/App/AppModel+Reminders.swift — saved reminder settings, scheduling, nudges and cleanup.
import Foundation
import NuMacroKit

extension AppModel {
    // MARK: Permission

    /// Reads the system permission without asking. Called when Reminders opens.
    func refreshReminderPermission() async {
        reminderPermission = await scheduler.permission()
    }

    // MARK: Settings

    /// Switches one reminder on or off. Turning the first one on asks for permission.
    /// Returns false when notifications are not allowed, so nothing is scheduled and it stays off.
    /// Changes run one at a time, so a quick off after on always ends off.
    @discardableResult
    func setReminder(_ kind: ReminderKind, enabled: Bool, now: Date = .now) async -> Bool {
        await serializedReminderChange { await self.applyReminder(kind, enabled: enabled, now: now) }
    }

    /// Changes the time of one reminder. Reschedules it right away when it is on.
    func setReminderTime(_ kind: ReminderKind, time: ReminderTime, now: Date = .now) async {
        await serializedReminderChange { await self.applyReminderTime(kind, time: time, now: now) }
    }

    /// Runs reminder changes in order, waiting for the previous one to finish first.
    private func serializedReminderChange<T: Sendable>(
        _ body: @escaping @MainActor () async -> T
    ) async -> T {
        let previous = reminderChangeTask
        let work = Task { @MainActor in
            _ = await previous?.value
            return await body()
        }
        reminderChangeTask = Task { @MainActor in
            _ = await work.value
        }
        return await work.value
    }

    private func applyReminder(_ kind: ReminderKind, enabled: Bool, now: Date) async -> Bool {
        guard enabled else {
            var updated = reminderSettings
            updated[kind].enabled = false
            saveReminders(updated)
            await scheduler.cancel(ids: ReminderCatalog.ids(for: kind))
            return true
        }
        reminderPermission = await scheduler.permission()
        if reminderPermission == .notDetermined {
            reminderPermission = await scheduler.requestPermission()
        }
        guard reminderPermission == .allowed else {
            var updated = reminderSettings
            updated[kind].enabled = false
            saveReminders(updated)
            await scheduler.cancel(ids: ReminderCatalog.ids(for: kind))
            return false
        }
        var updated = reminderSettings
        updated[kind].enabled = true
        saveReminders(updated)
        await scheduleUserReminder(kind, now: now)
        return true
    }

    private func applyReminderTime(_ kind: ReminderKind, time: ReminderTime, now: Date) async {
        var updated = reminderSettings
        updated[kind].time = time
        saveReminders(updated)
        guard updated[kind].enabled else { return }
        await scheduleUserReminder(kind, now: now)
    }

    /// Calendar weekday numbers the workout reminder fires on, from the plan's training days.
    var workoutWeekdays: [Int] {
        NudgePlan.workoutWeekdays(daysPerWeek: profile?.trainingDaysPerWeek ?? 4)
    }

    /// The notifications for one kind, in the voice rules. Empty when the kind is not schedulable.
    static func requests(for kind: ReminderKind, option: ReminderOption, workoutDays: Int) -> [ReminderRequest] {
        let hour = option.time.hour
        let minute = option.time.minute
        switch kind {
        case .weighIn:
            return [ReminderRequest(
                id: kind.notificationID,
                title: ReminderText.weighInTitle,
                body: ReminderText.weighInBody,
                trigger: .daily(hour: hour, minute: minute)
            )]
        case .breakfast:
            return [ReminderRequest(
                id: kind.notificationID,
                title: ReminderText.breakfastTitle,
                body: ReminderText.breakfastBody,
                trigger: .daily(hour: hour, minute: minute)
            )]
        case .lunch:
            return [ReminderRequest(
                id: kind.notificationID,
                title: ReminderText.lunchTitle,
                body: ReminderText.lunchBody,
                trigger: .daily(hour: hour, minute: minute)
            )]
        case .dinner:
            return [ReminderRequest(
                id: kind.notificationID,
                title: ReminderText.dinnerTitle,
                body: ReminderText.dinnerBody,
                trigger: .daily(hour: hour, minute: minute)
            )]
        case .workout:
            return NudgePlan.workoutWeekdays(daysPerWeek: workoutDays).map { weekday in
                ReminderRequest(
                    id: "reminder.workout.\(weekday)",
                    title: ReminderText.workoutTitle,
                    body: ReminderText.workoutBody,
                    trigger: .weekly(weekday: weekday, hour: hour, minute: minute)
                )
            }
        }
    }

    // MARK: Scene phase

    /// Called when the app becomes active: nudges are cancelled and the last open is saved,
    /// so nothing fires for an active user.
    func appDidBecomeActive(now: Date = .now) async {
        await cancelNudges()
        defaults.set(now, forKey: Key.lastOpen)
        await refreshReminderPermission()
    }

    /// Called when the app goes to the background: the user's own reminders are refreshed and
    /// the 3, 10 and 30-day nudges are cancelled and set again from now.
    func appDidEnterBackground(now: Date = .now) async {
        await rescheduleUserReminders(now: now)
        await scheduleNudges(from: now, now: now)
    }

    /// Cancels any pending nudges.
    func cancelNudges() async {
        await scheduler.cancel(ids: ReminderCatalog.nudgeIDs)
    }

    /// Cancels old nudges and schedules the next ones from `lastOpen`, skipping any day that
    /// already has one of the user's own reminders.
    func scheduleNudges(from lastOpen: Date, now: Date) async {
        await cancelNudges()
        guard await knownPermission() == .allowed else { return }
        let windowEnd = now.addingTimeInterval(45 * 86_400)
        let userDates = ReminderSchedule.fireDates(
            settings: reminderSettings,
            workoutWeekdays: workoutWeekdays,
            from: now,
            to: windowEnd,
            calendar: calendar
        )
        let dates = NudgePlan.dates(
            lastOpen: lastOpen,
            userReminders: userDates,
            now: now,
            calendar: calendar
        )
        let requests = dates.enumerated().compactMap { index, date -> ReminderRequest? in
            guard ReminderCatalog.nudgeIDs.indices.contains(index) else { return nil }
            return ReminderRequest(
                id: ReminderCatalog.nudgeIDs[index],
                title: ReminderText.nudgeTitle,
                body: ReminderText.nudgeBody(at: index),
                trigger: .once(date: date)
            )
        }
        await scheduler.schedule(requests)
    }

    // MARK: Delete everything

    /// Cancels every notification and turns all reminders off. Called by delete all data.
    func forgetReminders() async {
        await scheduler.cancel(ids: ReminderCatalog.allIDs)
        reminderSettings = ReminderSettings()
        defaults.removeObject(forKey: Key.reminders)
        defaults.removeObject(forKey: Key.lastOpen)
    }

    // MARK: Helpers

    private func knownPermission() async -> ReminderPermission {
        let current = await scheduler.permission()
        reminderPermission = current
        return current
    }

    private func saveReminders(_ updated: ReminderSettings) {
        reminderSettings = updated
        updated.save(to: defaults, key: Key.reminders)
    }

    private func scheduleUserReminder(_ kind: ReminderKind, now: Date) async {
        await scheduler.cancel(ids: ReminderCatalog.ids(for: kind))
        guard reminderSettings[kind].enabled, await knownPermission() == .allowed else { return }
        let requests = Self.requests(
            for: kind,
            option: reminderSettings[kind],
            workoutDays: profile?.trainingDaysPerWeek ?? 4
        )
        await scheduler.schedule(requests)
    }

    private func rescheduleUserReminders(now: Date) async {
        guard await knownPermission() == .allowed else { return }
        for kind in ReminderKind.allCases {
            await scheduler.cancel(ids: ReminderCatalog.ids(for: kind))
            guard reminderSettings[kind].enabled else { continue }
            let requests = Self.requests(
                for: kind,
                option: reminderSettings[kind],
                workoutDays: profile?.trainingDaysPerWeek ?? 4
            )
            await scheduler.schedule(requests)
        }
    }
}

/// Fire dates of the user's own repeating reminders, used to keep nudges off those days.
enum ReminderSchedule {
    static func fireDates(
        settings: ReminderSettings,
        workoutWeekdays: [Int],
        from start: Date,
        to end: Date,
        calendar: Calendar
    ) -> [Date] {
        guard start <= end else { return [] }
        var dates: [Date] = []
        var day = calendar.startOfDay(for: start)
        let lastDay = calendar.startOfDay(for: end)
        var steps = 0
        while day <= lastDay, steps < 400 {
            steps += 1
            let weekday = calendar.component(.weekday, from: day)
            for kind in ReminderKind.allCases where settings[kind].enabled {
                if kind == .workout, !workoutWeekdays.contains(weekday) { continue }
                let time = settings[kind].time
                if let date = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day),
                   date >= start, date <= end {
                    dates.append(date)
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = calendar.startOfDay(for: next)
        }
        return dates
    }
}
