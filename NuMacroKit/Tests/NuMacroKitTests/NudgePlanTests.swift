// NuMacroKit/Tests/NuMacroKitTests/NudgePlanTests.swift — nudge dates, collisions and workout weekdays.
import Foundation
import Testing
@testable import NuMacroKit

struct NudgePlanTests {
    private func makeCalendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier) ?? .gmt
        return calendar
    }

    private let utc = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private func date(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, calendar: Calendar
    ) throws -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return try #require(calendar.date(from: components))
    }

    // MARK: Table of last opens

    @Test func nudgeDatesAtTenLocalForOrdinaryOpens() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        let now = lastOpen
        let dates = NudgePlan.dates(lastOpen: lastOpen, userReminders: [], now: now, calendar: utc)
        #expect(dates == [
            try date(2026, 1, 4, 10, 0, calendar: utc),
            try date(2026, 1, 11, 10, 0, calendar: utc),
            try date(2026, 1, 31, 10, 0, calendar: utc)
        ])
    }

    @Test func monthEndAndLeapDayMoveCorrectly() throws {
        let monthEnd = try date(2026, 1, 29, 12, 0, calendar: utc)
        #expect(NudgePlan.dates(lastOpen: monthEnd, now: monthEnd, calendar: utc) == [
            try date(2026, 2, 1, 10, 0, calendar: utc),
            try date(2026, 2, 8, 10, 0, calendar: utc),
            try date(2026, 2, 28, 10, 0, calendar: utc)
        ])

        let leap = try date(2028, 2, 27, 12, 0, calendar: utc)
        #expect(NudgePlan.dates(lastOpen: leap, now: leap, calendar: utc) == [
            try date(2028, 3, 1, 10, 0, calendar: utc),
            try date(2028, 3, 8, 10, 0, calendar: utc),
            try date(2028, 3, 28, 10, 0, calendar: utc)
        ])
    }

    @Test func timeChangesKeepTenLocal() throws {
        let ny = makeCalendar("America/New_York")

        // Spring forward on 2026-03-08: the 3-day nudge lands after the change at 10:00 EDT.
        let spring = try date(2026, 3, 6, 12, 0, calendar: ny)
        let springDates = NudgePlan.dates(lastOpen: spring, now: spring, calendar: ny)
        #expect(springDates == [
            try date(2026, 3, 9, 10, 0, calendar: ny),
            try date(2026, 3, 16, 10, 0, calendar: ny),
            try date(2026, 4, 5, 10, 0, calendar: ny)
        ])
        #expect(springDates.allSatisfy { ny.component(.hour, from: $0) == 10 })

        // Fall back on 2026-11-01: the 3-day nudge still shows 10:00 EST.
        let fall = try date(2026, 10, 30, 12, 0, calendar: ny)
        let fallDates = NudgePlan.dates(lastOpen: fall, now: fall, calendar: ny)
        #expect(fallDates == [
            try date(2026, 11, 2, 10, 0, calendar: ny),
            try date(2026, 11, 9, 10, 0, calendar: ny),
            try date(2026, 11, 29, 10, 0, calendar: ny)
        ])
        #expect(fallDates.allSatisfy { ny.component(.hour, from: $0) == 10 })
        // Crossing the time change, 3 calendar days is 69 hours in spring and 71 in fall.
        #expect(springDates[0].timeIntervalSince(spring) == 69 * 3_600)
        #expect(fallDates[0].timeIntervalSince(fall) == 71 * 3_600)
    }

    // MARK: Collisions with user reminders

    @Test func userReminderDayMovesTheNudge() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        let reminder = try date(2026, 1, 4, 7, 30, calendar: utc)
        let dates = NudgePlan.dates(
            lastOpen: lastOpen, userReminders: [reminder], now: lastOpen, calendar: utc
        )
        #expect(dates == [
            try date(2026, 1, 5, 10, 0, calendar: utc),
            try date(2026, 1, 11, 10, 0, calendar: utc),
            try date(2026, 1, 31, 10, 0, calendar: utc)
        ])
    }

    @Test func consecutiveUserRemindersMoveTheNudgeFurther() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        let reminders = try (4...5).map { try date(2026, 1, $0, 8, 0, calendar: utc) }
        let dates = NudgePlan.dates(
            lastOpen: lastOpen, userReminders: reminders, now: lastOpen, calendar: utc
        )
        #expect(dates[0] == (try date(2026, 1, 6, 10, 0, calendar: utc)))
    }

    @Test func nudgesNeverShareADayEvenWhenMovedTogether() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        // User reminders every day from Jan 4 through Jan 10 push the 3-day nudge onto Jan 11,
        // which is where the 10-day nudge wants to land.
        let reminders = try (4...10).map { try date(2026, 1, $0, 9, 0, calendar: utc) }
        let dates = NudgePlan.dates(
            lastOpen: lastOpen, userReminders: reminders, now: lastOpen, calendar: utc
        )
        let days = dates.map { utc.startOfDay(for: $0) }
        #expect(Set(days).count == dates.count)
        #expect(dates.count == 3)
        #expect(dates[0] == (try date(2026, 1, 11, 10, 0, calendar: utc)))
        #expect(dates[1] == (try date(2026, 1, 12, 10, 0, calendar: utc)))
        #expect(dates[2] == (try date(2026, 1, 31, 10, 0, calendar: utc)))
    }

    @Test func aReminderEveryDaySkipsTheNudges() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        let first = try date(2026, 1, 1, 7, 30, calendar: utc)
        let daily = (0...60).map { first.addingTimeInterval(Double($0) * 86_400) }
        #expect(NudgePlan.dates(lastOpen: lastOpen, userReminders: daily, now: lastOpen, calendar: utc).isEmpty)
    }

    @Test func neverMoreThanOneNudgeADay() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        // User reminders on the 10-day target day move it into a busy stretch.
        let reminders = try (11...20).map { try date(2026, 1, $0, 12, 0, calendar: utc) }
        let dates = NudgePlan.dates(
            lastOpen: lastOpen, userReminders: reminders, now: lastOpen, calendar: utc
        )
        let days = dates.map { utc.startOfDay(for: $0) }
        #expect(Set(days).count == dates.count)
        #expect(dates.allSatisfy { utc.component(.hour, from: $0) == 10 })
    }

    // MARK: After 30 days and past dates

    @Test func onlyThreeNudgesAndNothingPastThirtyDays() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        let dates = NudgePlan.dates(lastOpen: lastOpen, now: lastOpen, calendar: utc)
        #expect(dates.count == 3)
        let thirtyDays = try date(2026, 1, 31, 10, 0, calendar: utc)
        #expect(dates.last == thirtyDays)
        #expect(dates.allSatisfy { $0 <= thirtyDays })
    }

    @Test func pastNudgesAreDroppedNotMoved() throws {
        let lastOpen = try date(2026, 1, 1, 12, 0, calendar: utc)
        let now = try date(2026, 1, 6, 12, 0, calendar: utc)
        let dates = NudgePlan.dates(lastOpen: lastOpen, userReminders: [], now: now, calendar: utc)
        #expect(dates == [
            try date(2026, 1, 11, 10, 0, calendar: utc),
            try date(2026, 1, 31, 10, 0, calendar: utc)
        ])

        let afterAll = try date(2026, 2, 10, 12, 0, calendar: utc)
        #expect(NudgePlan.dates(lastOpen: lastOpen, userReminders: [], now: afterAll, calendar: utc).isEmpty)
    }

    // MARK: Workout weekdays

    @Test func workoutWeekdaysFollowTrainingDays() {
        #expect(NudgePlan.workoutWeekdays(daysPerWeek: 1) == [2])
        #expect(NudgePlan.workoutWeekdays(daysPerWeek: 2).count == 2)
        #expect(NudgePlan.workoutWeekdays(daysPerWeek: 3) == [2, 4, 6])
        #expect(NudgePlan.workoutWeekdays(daysPerWeek: 4).count == 4)
        #expect(NudgePlan.workoutWeekdays(daysPerWeek: 5) == [2, 3, 4, 5, 6])
        #expect(NudgePlan.workoutWeekdays(daysPerWeek: 6) == [2, 3, 4, 5, 6, 7])
        #expect(NudgePlan.workoutWeekdays(daysPerWeek: 7) == [2, 3, 4, 5, 6, 7])
        for days in 1...7 {
            let weekdays = NudgePlan.workoutWeekdays(daysPerWeek: days)
            #expect(Set(weekdays).count == weekdays.count)
            #expect(weekdays.allSatisfy { (1...7).contains($0) })
        }
    }
}
