// Sources/Features/Today/EventText.swift — words for event goals: countdown, reachable weight and the choices after the day.
import Foundation

/// Every user-facing line about an event. Calm and factual: no pressure, no urgency, no judgment.
enum EventText {
    static let addEventTitle = String(localized: "Add an event date")
    static let addEventDetail = String(localized: "Set a date like a wedding or a trip to see how the plan lines up.")
    static let eventNameLabel = String(localized: "Event name (optional)")
    static let eventNamePlaceholder = String(localized: "For example Sam's wedding")
    static let eventDateLabel = String(localized: "Event date")
    static let dateCaption = String(localized: "Pick a date between 14 days and a year from today.")
    static let dateProblem = String(localized: "Choose an event date between 14 days and a year from today.")
    static let sectionLabel = String(localized: "Event date")
    static let moveDate = String(localized: "Move the date")
    static let changeGoalWeight = String(localized: "Change the goal weight")
    static let keepPlan = String(localized: "Keep the plan")
    static let eventDayLabel = String(localized: "Event day")
    static let chartFallbackName = String(localized: "Event")
    static let choicesNote = String(
        localized: "You can move the date, change the goal weight, or keep the plan as it is."
    )
    static let summaryChoicesNote = String(
        localized: "Go back to change the date or goal weight, or keep the plan as it is."
    )

    /// "45 days to Sam's wedding", "1 day to Sam's wedding", "Today is Sam's wedding".
    static func countdown(daysLeft: Int, name: String?) -> String {
        let label = displayName(name) ?? String(localized: "your event")
        if daysLeft <= 0 {
            return String(localized: "Today is \(label)")
        }
        if daysLeft == 1 {
            return String(localized: "1 day to \(label)")
        }
        return String(localized: "\(daysLeft) days to \(label)")
    }

    /// What the plan reaches by the event date, in the user's own numbers.
    static func reachable(weightText: String, goalText: String, date: Date) -> String {
        let day = date.formatted(date: .long, time: .omitted)
        return String(
            localized: "At your plan's pace, you'd reach about \(weightText) by \(day). Your goal is \(goalText)."
        )
    }

    /// The line after the event day has passed.
    static func eventPassed(trendText: String, name: String?) -> String {
        if let label = displayName(name) {
            return String(localized: "\(label) has passed. Your trend weight is \(trendText).")
        }
        return String(localized: "Your event day has passed. Your trend weight is \(trendText).")
    }

    /// The event name trimmed, or nil when blank.
    static func displayName(_ name: String?) -> String? {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Every static line, for copy checks.
    static var allLines: [String] {
        [
            addEventTitle, addEventDetail, eventNameLabel, eventNamePlaceholder, eventDateLabel,
            dateCaption, dateProblem, sectionLabel, moveDate, changeGoalWeight, keepPlan,
            eventDayLabel, chartFallbackName, choicesNote, summaryChoicesNote
        ]
    }
}
