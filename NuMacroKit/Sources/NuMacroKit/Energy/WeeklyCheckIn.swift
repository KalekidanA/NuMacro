// NuMacroKit/Sources/NuMacroKit/Energy/WeeklyCheckIn.swift — what was done in the week before a weekly check, and what the check changed.
import Foundation

public struct WeeklyCheckIn: Sendable, Equatable {
    /// 1 for the first full week of the plan.
    public let weekNumber: Int
    public let workoutsDone: Int
    public let workoutsPlanned: Int
    public let daysLogged: Int
    public let daysNearCalories: Int
    public let daysProteinMet: Int
    /// Signed. Nil without enough weigh-ins.
    public let kgPerWeek: Double?
    public let reason: AdjusterReason
    public let caloriesBefore: Int
    public let caloriesNow: Int

    /// Days a check-in stays available after its check.
    public static let availableDays = 7

    /// Covers the 7 full days before `checkedOn`. Nil once the check is over 7 days old.
    ///
    /// - Parameters:
    ///   - result: The saved check, made on `checkedOn` in week `weekIndex`.
    ///   - previousOffsetKcal: The offset before that check.
    ///   - weightKg: Current weight. Both calorie numbers use it, so they differ only by the check.
    ///   - workouts: When each finished workout started.
    public static func make(
        result: WeeklyAdjustment,
        weekIndex: Int,
        checkedOn: Date,
        previousOffsetKcal: Int,
        profile: UserProfile,
        weightKg: Double,
        samples: [WeightSample],
        intake: [DayIntake],
        workouts: [Date],
        workoutsPerWeek: Int,
        today: Date,
        calendar: Calendar = .current
    ) -> WeeklyCheckIn? {
        let checkDay = calendar.startOfDay(for: checkedOn)
        let age = calendar.dateComponents([.day], from: checkDay, to: calendar.startOfDay(for: today)).day ?? 0
        guard age <= availableDays,
              let weekStart = calendar.date(byAdding: .day, value: -7, to: checkDay)
        else { return nil }

        let logged = Intake.loggedDays(
            intake, last: 7, planStart: profile.startDate, today: checkedOn, calendar: calendar
        )
        let planStart = calendar.startOfDay(for: profile.startDate)
        let planSamples = samples.filter {
            let day = calendar.startOfDay(for: $0.date)
            return day >= planStart && day <= checkDay
        }
        func calories(offset: Int) -> Int {
            Targets.make(
                profile: profile, weightKg: weightKg, offsetKcal: offset, on: today, calendar: calendar
            ).calories
        }
        return WeeklyCheckIn(
            weekNumber: max(weekIndex, 1),
            workoutsDone: workouts.filter { $0 >= weekStart && $0 < checkDay }.count,
            workoutsPlanned: workoutsPerWeek,
            daysLogged: logged.count,
            daysNearCalories: logged.filter(\.isNearCalories).count,
            daysProteinMet: logged.filter(\.isProteinMet).count,
            kgPerWeek: RateOfChange.observed(samples: planSamples, calendar: calendar)?.kgPerWeek,
            reason: result.reason,
            caloriesBefore: calories(offset: previousOffsetKcal),
            caloriesNow: calories(offset: result.offsetKcal)
        )
    }
}
