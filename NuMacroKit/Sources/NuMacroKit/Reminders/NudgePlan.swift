// NuMacroKit/Sources/NuMacroKit/Reminders/NudgePlan.swift — when the 3, 10 and 30-day nudges fire.
import Foundation

/// Decides the re-engagement nudge dates. Pure and testable; the app schedules the notifications.
/// Rules are in plan 2.14 "Reminders".
public enum NudgePlan {
    /// Days away from the app before each nudge. After the third one nothing more is scheduled.
    public static let delaysInDays = [3, 10, 30]
    /// Local hour nudges land on.
    public static let hour = 10
    /// Local minute nudges land on.
    public static let minute = 0
    /// How many days a nudge may move to get off busy days. A plan with at most 6 training days
    /// always leaves one day free each week. With no free day within a week (for example a daily
    /// weigh-in reminder), the nudge is skipped.
    static let maxShiftDays = 7

    #if DEBUG
    /// Debug-only constant. Set to `[1, 2, 3]` to schedule nudges 1, 2 and 3 minutes after the app
    /// goes to the background instead of 3, 10 and 30 days, so Kal can check them on a phone.
    /// Leave `nil` for normal behavior.
    public static let debugDelayMinutes: [Int]? = nil
    #endif

    /// Nudge dates at 3, 10 and 30 days after `lastOpen` at 10:00 local time.
    /// Any date already past at `now` is left out. A nudge on a day that already has one of
    /// `userReminders` moves to the next day at 10:00, and no two nudges ever share a day.
    /// If every day for the next week is busy (like a daily reminder), that nudge is skipped.
    public static func dates(
        lastOpen: Date,
        userReminders: [Date] = [],
        now: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        #if DEBUG
        if let minutes = debugDelayMinutes {
            return minutes
                .map { lastOpen.addingTimeInterval(Double($0) * 60) }
                .filter { $0 > now }
                .sorted()
        }
        #endif
        let reminderDays = Set(userReminders.map { calendar.startOfDay(for: $0) })
        let baseDay = calendar.startOfDay(for: lastOpen)
        var usedDays = Set<Date>()
        var result: [Date] = []
        for delay in delaysInDays {
            guard let target = calendar.date(byAdding: .day, value: delay, to: baseDay) else { continue }
            var day = calendar.startOfDay(for: target)
            var candidate = date(on: day, calendar: calendar)
            // A nudge that is already past is dropped rather than pushed forward.
            if candidate <= now { continue }
            var steps = 0
            while reminderDays.contains(day) || usedDays.contains(day), steps < maxShiftDays {
                steps += 1
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = calendar.startOfDay(for: next)
                candidate = date(on: day, calendar: calendar)
            }
            // Busy every day within the shift, like a daily reminder: the nudge is skipped.
            guard candidate > now, !reminderDays.contains(day), !usedDays.contains(day) else { continue }
            usedDays.insert(day)
            result.append(candidate)
        }
        return result.sorted()
    }

    /// Calendar weekday numbers (1 is Sunday) for a plan that trains `daysPerWeek` days.
    /// Used so the workout reminder only fires on the plan's days.
    public static func workoutWeekdays(daysPerWeek: Int) -> [Int] {
        switch daysPerWeek {
        case ...1: return [2]
        case 2: return [2, 5]
        case 3: return [2, 4, 6]
        case 4: return [2, 3, 5, 6]
        case 5: return [2, 3, 4, 5, 6]
        default: return [2, 3, 4, 5, 6, 7]
        }
    }

    /// 10:00 in the local time zone, so a time change never shifts the hour.
    private static func date(on day: Date, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
            ?? day.addingTimeInterval(Double(hour * 3_600 + minute * 60))
    }
}
