// NuMacroKit/Sources/NuMacroKit/Projection/ThreePathProjection.swift — deterministic three-path weight projections (no change, your pace, full plan).
import Foundation

/// One weekly point carrying all three projected lines in kg.
public struct ThreePathPoint: Equatable, Sendable {
    /// Weeks since the start date (0 is the start weight).
    public let week: Int
    /// Where weight stays with old habits (maintenance calories, baseline rate).
    public let noChangeKg: Double
    /// Projected from the user's actual adherence and observed rate.
    public let yourPaceKg: Double
    /// Projected from following every workout and hitting targets.
    public let fullPlanKg: Double

    public init(week: Int, noChangeKg: Double, yourPaceKg: Double, fullPlanKg: Double) {
        self.week = week
        self.noChangeKg = noChangeKg
        self.yourPaceKg = yourPaceKg
        self.fullPlanKg = fullPlanKg
    }
}

public enum ThreePathProjection {
    /// The observed rate is only blended in once there are at least 14 days of data.
    public static let minimumObservedDays = 14

    /// How many weeks the chart covers: to the event date if set, otherwise until the full plan
    /// reaches the target weight, otherwise 12. Always 4 to 52.
    public static func horizonWeeks(
        profile: UserProfile,
        plannedKgPerWeek: Double,
        calendar: Calendar = .current
    ) -> Int {
        var weeks = 12
        if let event = profile.eventDate {
            let start = calendar.startOfDay(for: profile.startDate)
            let end = calendar.startOfDay(for: event)
            let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0
            weeks = (days + 6) / 7
        } else if let target = profile.targetWeightKg, plannedKgPerWeek != 0 {
            let exact = (target - profile.startWeightKg) / plannedKgPerWeek
            // Negative means the plan moves away from the target, so keep the default.
            if exact > 0 { weeks = Int(min(exact, 52).rounded(.up)) }
        }
        return min(max(weeks, 4), 52)
    }

    /// The app's entry point: the three lines for a profile and its weigh-in log.
    /// Only weigh-ins since the plan started count, so weight history imported from Apple Health
    /// can't be mistaken for progress on the plan.
    public static func make(
        profile: UserProfile,
        samples: [WeightSample],
        targets: Targets,
        adherence: Double? = nil,
        today: Date,
        calendar: Calendar = .current
    ) -> [ThreePathPoint] {
        let start = calendar.startOfDay(for: profile.startDate)
        let end = calendar.startOfDay(for: today)
        let planSamples = samples.filter {
            let day = calendar.startOfDay(for: $0.date)
            return day >= start && day <= end
        }
        let observed = RateOfChange.observed(samples: planSamples, calendar: calendar)
        let planned = targets.plannedKgPerWeek
        // Someone who keeps going past the planned weeks still sees today on the chart.
        let elapsedDays = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        let elapsedWeeks = (max(elapsedDays, 0) + 6) / 7
        return project(
            startWeightKg: profile.startWeightKg,
            weeks: max(elapsedWeeks, horizonWeeks(profile: profile, plannedKgPerWeek: planned, calendar: calendar)),
            targetKgPerWeek: planned,
            adherence: adherence,
            observedKgPerWeek: observed?.kgPerWeek,
            observedDays: observed?.days ?? 0
        )
    }

    /// Projects three weekly lines from week 0 through `weeks`.
    ///
    /// - Parameters:
    ///   - startWeightKg: Weight in kg at week 0 (the plan's start date).
    ///   - weeks: Number of weeks to project forward.
    ///   - targetKgPerWeek: Signed planned rate (negative = losing). Use `Targets.plannedKgPerWeek`.
    ///   - baselineKgPerWeek: Signed rate with no change in habits; defaults to 0 (weight stays flat).
    ///   - adherence: Share of the plan followed, clamped to 0...1. Pass `nil` while it isn't tracked:
    ///     your pace is then the observed rate, or the full plan until there is one.
    ///   - observedKgPerWeek: Signed observed rate from the trend line, if available.
    ///   - observedDays: Days of weigh-in data behind the observed rate; observed is ignored below 14.
    public static func project(
        startWeightKg: Double,
        weeks: Int,
        targetKgPerWeek: Double,
        baselineKgPerWeek: Double = 0,
        adherence: Double?,
        observedKgPerWeek: Double? = nil,
        observedDays: Int = 0
    ) -> [ThreePathPoint] {
        let observed = observedDays >= minimumObservedDays ? observedKgPerWeek : nil
        let paceRate: Double
        if let adherence {
            let clamped = min(max(adherence, 0), 1)
            let planned = baselineKgPerWeek + clamped * (targetKgPerWeek - baselineKgPerWeek)
            paceRate = observed.map { (planned + $0) / 2 } ?? planned
        } else {
            paceRate = observed ?? targetKgPerWeek
        }

        let totalWeeks = max(weeks, 0)
        return (0...totalWeeks).map { week in
            let w = Double(week)
            return ThreePathPoint(
                week: week,
                noChangeKg: startWeightKg + baselineKgPerWeek * w,
                yourPaceKg: startWeightKg + paceRate * w,
                fullPlanKg: startWeightKg + targetKgPerWeek * w
            )
        }
    }
}
