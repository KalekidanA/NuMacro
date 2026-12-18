// NuMacroKit/Sources/NuMacroKit/Events/EventPlan.swift — how an event date lines up with the plan, at a safe pace.
import Foundation

/// The facts behind an event countdown (for example a wedding or a trip).
/// The app never speeds past the safe limits in plan 2.3 to meet a date. It says what is reachable
/// at the plan's pace and lets the user decide.
public struct EventPlan: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        /// The goal weight is reached by the event date at the pace the plan uses.
        case onTime
        /// The goal weight needs more time. `reachableKg` is the weight at the event date at the plan's pace.
        case needsMoreTime(reachableKg: Double)
        /// The goal has no weight target (maintain, recomp or no goal weight set).
        case noWeightGoal
    }

    /// Earliest allowed event date, in days from today.
    public static let minimumDays = 14
    /// Furthest allowed event date, in days from today.
    public static let maximumDays = 365
    /// Weights show one decimal, so a value this close to the goal counts as reached.
    public static let toleranceKg = 0.05

    /// Calendar days from today to the event. 0 on the day, negative after it has passed.
    public let daysLeft: Int
    /// Whole weeks left, rounded up. 0 on and after the day.
    public let weeksLeft: Int
    /// Signed kg per week needed to reach the goal weight by the event date (negative = losing).
    public let neededKgPerWeek: Double
    /// Signed kg per week the plan uses: never faster than the chosen pace, never past the safe limits.
    public let usedKgPerWeek: Double
    /// Weight expected at the event date at `usedKgPerWeek`.
    public let reachableKg: Double
    public let status: Status

    // MARK: Calendar helpers

    /// Whole calendar days from `today` to `eventDate` (0 on the day, negative once passed).
    public static func daysLeft(eventDate: Date, today: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: today)
        let end = calendar.startOfDay(for: eventDate)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    /// True when the date is between 14 days and 365 days ahead, inclusive.
    public static func isAllowedDate(eventDate: Date, today: Date, calendar: Calendar = .current) -> Bool {
        let days = daysLeft(eventDate: eventDate, today: today, calendar: calendar)
        return days >= minimumDays && days <= maximumDays
    }

    // MARK: Plan

    /// The event plan for a profile, or nil when no event date is set.
    public static func make(
        profile: UserProfile,
        currentWeightKg: Double,
        today: Date,
        calendar: Calendar = .current
    ) -> EventPlan? {
        guard let eventDate = profile.eventDate else { return nil }
        let days = daysLeft(eventDate: eventDate, today: today, calendar: calendar)
        let weeks = Double(max(days, 0)) / 7.0
        let weeksLeft = (max(days, 0) + 6) / 7

        let targets = Targets.make(
            profile: profile,
            weightKg: currentWeightKg,
            offsetKcal: 0,
            on: today,
            calendar: calendar
        )
        let usedRate = usedKgPerWeek(profile: profile, targets: targets, weightKg: currentWeightKg)
        let reachable = currentWeightKg + usedRate * weeks

        let direction = profile.goal.direction
        guard direction != 0, let target = profile.targetWeightKg else {
            return EventPlan(
                daysLeft: days,
                weeksLeft: weeksLeft,
                neededKgPerWeek: 0,
                usedKgPerWeek: usedRate,
                reachableKg: reachable,
                status: .noWeightGoal
            )
        }

        let needed = days > 0 ? (target - currentWeightKg) / weeks : 0
        let onTime = direction < 0
            ? reachable <= target + toleranceKg
            : reachable >= target - toleranceKg
        let status: Status = onTime ? .onTime : .needsMoreTime(reachableKg: reachable)
        return EventPlan(
            daysLeft: days,
            weeksLeft: weeksLeft,
            neededKgPerWeek: needed,
            usedKgPerWeek: usedRate,
            reachableKg: reachable,
            status: status
        )
    }

    /// Signed kg per week the plan can use toward the goal: the plan's own rate after floors and
    /// doctor limits, clamped so it never beats the chosen pace (or the safe limits in 2.3) and
    /// never moves away from the goal.
    private static func usedKgPerWeek(profile: UserProfile, targets: Targets, weightKg: Double) -> Double {
        let direction = profile.goal.direction
        guard direction != 0 else { return 0 }
        let chosenPercent = GoalRate.weeklyPercent(profile: profile)
        let chosen = weightKg * chosenPercent / 100 * Double(direction)
        let raw = targets.plannedKgPerWeek
        switch direction {
        case 1:
            return min(max(raw, 0), chosen)
        default:
            return max(min(raw, 0), chosen)
        }
    }
}
