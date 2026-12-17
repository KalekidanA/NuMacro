// NuMacroKit/Sources/NuMacroKit/Training/Deload.swift — one deload week after every five training weeks.
import Foundation

public enum Deload {
    /// True when `today` falls in a deload week (plan 2.8 "Deload").
    ///
    /// A training week is a calendar week with at least one finished workout since the last deload week
    /// or since the last gap of 7 or more days without a workout (which already was a rest).
    ///
    /// - Parameters:
    ///   - programStart: When the plan started; earlier sessions are ignored.
    ///   - sessions: One date per finished workout.
    ///   - today: The day to check.
    public static func isDeload(
        programStart: Date,
        sessions: [Date],
        today: Date,
        calendar: Calendar = .current
    ) -> Bool {
        let startDay = calendar.startOfDay(for: programStart)
        let todayDay = calendar.startOfDay(for: today)
        let days = Array(
            Set(
                sessions
                    .map { calendar.startOfDay(for: $0) }
                    .filter { $0 >= startDay && $0 <= todayDay }
            )
        ).sorted()
        guard !days.isEmpty else { return false }

        // A week or more since the last workout is a rest in itself, so no deload week is due.
        if let last = days.last,
           let gapToToday = calendar.dateComponents([.day], from: last, to: todayDay).day,
           gapToToday >= 7 {
            return false
        }

        // Earlier gaps of 7 or more days between sessions restart the count.
        var segmentStart = 0
        if days.count > 1 {
            for index in 1..<days.count {
                let gap = calendar.dateComponents([.day], from: days[index - 1], to: days[index]).day ?? 0
                if gap >= 7 { segmentStart = index }
            }
        }
        let segment = days[segmentStart...]

        guard let firstSession = segment.first,
              let firstWeek = weekStart(for: firstSession, calendar: calendar),
              let todayWeek = weekStart(for: todayDay, calendar: calendar)
        else { return false }

        var sessionWeeks: Set<Date> = []
        for day in segment {
            if let week = weekStart(for: day, calendar: calendar) {
                sessionWeeks.insert(week)
            }
        }

        var trainingWeeks = 0
        var deloadWeek: Date?
        var week = firstWeek
        while week <= todayWeek {
            let isCurrentWeek = week == todayWeek
            if let pending = deloadWeek, pending == week {
                deloadWeek = nil
                trainingWeeks = 0
                if isCurrentWeek { return true }
            } else if sessionWeeks.contains(week) {
                trainingWeeks += 1
                if trainingWeeks == 5 {
                    deloadWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: week)
                }
                if isCurrentWeek { return false }
            } else if isCurrentWeek {
                return false
            }

            guard let nextWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: week) else { break }
            week = nextWeek
        }
        return false
    }

    /// The start of the calendar week that contains `date`.
    private static func weekStart(for date: Date, calendar: Calendar) -> Date? {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start
    }
}
