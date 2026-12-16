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

    /// Projects three weekly lines from week 0 through `weeks`.
    ///
    /// - Parameters:
    ///   - startWeightKg: Current trend weight in kg at week 0.
    ///   - weeks: Number of weeks to project forward.
    ///   - targetKgPerWeek: Signed planned rate (negative = losing).
    ///   - baselineKgPerWeek: Signed rate with no change in habits; defaults to 0 (weight stays flat).
    ///   - adherence: Share of the plan followed, clamped to 0...1.
    ///   - observedKgPerWeek: Signed observed rate from the trend line, if available.
    ///   - observedDays: Days of weigh-in data behind the observed rate; observed is ignored below 14.
    public static func project(
        startWeightKg: Double,
        weeks: Int,
        targetKgPerWeek: Double,
        baselineKgPerWeek: Double = 0,
        adherence: Double,
        observedKgPerWeek: Double? = nil,
        observedDays: Int = 0
    ) -> [ThreePathPoint] {
        let clampedAdherence = min(max(adherence, 0), 1)
        var paceRate = baselineKgPerWeek + clampedAdherence * (targetKgPerWeek - baselineKgPerWeek)
        if let observed = observedKgPerWeek, observedDays >= minimumObservedDays {
            paceRate = (paceRate + observed) / 2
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
