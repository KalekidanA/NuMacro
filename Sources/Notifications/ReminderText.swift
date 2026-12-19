// Sources/Notifications/ReminderText.swift — all words for Settings > Reminders and the notifications it sends.
import Foundation

/// Copy for reminders and quiet-day nudges. Kept in one place so the voice rules can be checked.
enum ReminderText {
    // MARK: Settings > Reminders

    static let title = String(localized: "Reminders")
    static let rowSubtitle = String(localized: "Weigh-ins, workouts and meals")
    static let intro = String(localized: "Turn on only the reminders you want. They are all off to start.")
    static let permissionDenied = String(localized: "Notifications are off for NuMacro. Turn them on in iPhone Settings to get reminders.")
    static let openSettings = String(localized: "Open Settings")
    static let quietDaysTitle = String(localized: "Quiet days")
    static let nudgeNote = String(localized: "If you step away, NuMacro sends one note after 3 days, one after 10 and one after 30, then stops.")
    static let scheduleNote = String(localized: "Times follow your phone's clock.")
    static let workoutDaysNote = String(localized: "Workout reminders follow your plan's training days.")
    static let timeLabel = String(localized: "Time")

    /// "Off", "1 reminder on" or "3 reminders on", shown in Settings.
    static func rowSummary(enabledCount: Int) -> String {
        switch enabledCount {
        case 0: String(localized: "Off")
        case 1: String(localized: "1 reminder on")
        default: String(localized: "\(enabledCount) reminders on")
        }
    }

    // MARK: Kinds

    static func kindTitle(_ kind: ReminderKind) -> String {
        switch kind {
        case .weighIn: String(localized: "Weigh-in")
        case .workout: String(localized: "Workout days")
        case .breakfast: String(localized: "Breakfast")
        case .lunch: String(localized: "Lunch")
        case .dinner: String(localized: "Dinner")
        }
    }

    static func kindDetail(_ kind: ReminderKind) -> String {
        switch kind {
        case .weighIn: String(localized: "A daily prompt to log your weight.")
        case .workout: String(localized: "Fires only on your plan's training days.")
        case .breakfast: String(localized: "A daily prompt to log breakfast.")
        case .lunch: String(localized: "A daily prompt to log lunch.")
        case .dinner: String(localized: "A daily prompt to log dinner.")
        }
    }

    /// "Your training days: Mon, Wed, Fri", using the phone's language and weekday names.
    static func workoutDaysDetail(weekdays: [Int], calendar: Calendar = .current) -> String {
        let symbols = calendar.shortWeekdaySymbols
        let names = weekdays.compactMap { weekday -> String? in
            let index = weekday - 1
            return symbols.indices.contains(index) ? symbols[index] : nil
        }
        guard !names.isEmpty else { return String(localized: "Fires only on your plan's training days.") }
        return String(localized: "Your training days: \(names.joined(separator: ", "))")
    }

    // MARK: Notification texts

    static let weighInTitle = String(localized: "Weigh-in")
    static let weighInBody = String(localized: "Step on the scale and log it when you can. One reading is one point in the trend.")
    static let workoutTitle = String(localized: "Workout day")
    static let workoutBody = String(localized: "Your session is ready when you are. Open Train to see today's plan.")
    static let breakfastTitle = String(localized: "Breakfast")
    static let breakfastBody = String(localized: "Log breakfast when you get a moment so the day's totals stay accurate.")
    static let lunchTitle = String(localized: "Lunch")
    static let lunchBody = String(localized: "Log lunch when you get a moment so the day's totals stay accurate.")
    static let dinnerTitle = String(localized: "Dinner")
    static let dinnerBody = String(localized: "Add dinner to close out today's log.")

    static let restDoneTitle = String(localized: "Rest done")
    static let restDoneBody = String(localized: "Your next set is ready when you are.")

    static let nudgeTitle = String(localized: "Your plan is here")
    static let nudge3Body = String(localized: "Your plan is still here when you're ready. Today works as well as any day.")
    static let nudge10Body = String(localized: "Your plan is still here. One weigh-in or one meal picks up where you left off.")
    static let nudge30Body = String(localized: "It has been a month. Your plan is ready when you are. One small step today works.")

    static func nudgeBody(at index: Int) -> String {
        switch index {
        case 0: nudge3Body
        case 1: nudge10Body
        default: nudge30Body
        }
    }

    /// Every static and sample line, for copy checks.
    static var allLines: [String] {
        var lines: [String] = [
            title, rowSubtitle, intro, permissionDenied, openSettings, quietDaysTitle,
            nudgeNote, scheduleNote, workoutDaysNote, timeLabel,
            rowSummary(enabledCount: 0), rowSummary(enabledCount: 1), rowSummary(enabledCount: 3),
            weighInTitle, weighInBody, workoutTitle, workoutBody,
            breakfastTitle, breakfastBody, lunchTitle, lunchBody, dinnerTitle, dinnerBody,
            restDoneTitle, restDoneBody,
            nudgeTitle, nudgeBody(at: 0), nudgeBody(at: 1), nudgeBody(at: 2)
        ]
        for kind in ReminderKind.allCases {
            lines.append(kindTitle(kind))
            lines.append(kindDetail(kind))
        }
        lines.append(workoutDaysDetail(weekdays: [2, 4, 6]))
        lines.append(workoutDaysDetail(weekdays: []))
        return lines
    }
}
