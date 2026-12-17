// NuMacroKit/Sources/NuMacroKit/Energy/ExpenditureEstimator.swift — learns real expenditure from logged food and weight change.
import Foundation

public enum ExpenditureEstimator {
    public static let windowDays = 14
    public static let minimumLoggedDays = 10
    /// Smaller gaps than this are noise.
    public static let minimumGapKcal = 50.0
    public static let maximumWeeklyStepKcal = 150.0
    public static let offsetRange = -600...600

    /// Average calories of the logged days minus what the weight change stored or released.
    /// Nil with fewer than 10 logged days in the last 14.
    public static func observedKcal(
        intake: [DayIntake],
        kgPerWeek: Double,
        planStart: Date,
        today: Date,
        calendar: Calendar = .current
    ) -> Double? {
        let logged = Intake.loggedDays(
            intake, last: windowDays, planStart: planStart, today: today, calendar: calendar
        )
        guard logged.count >= minimumLoggedDays else { return nil }
        let average = logged.map(\.kcal).reduce(0, +) / Double(logged.count)
        return average - kgPerWeek * 7700 / 7
    }

    /// Moves the offset half of the way to the observed expenditure, in small weekly steps.
    /// `tdee` is the formula's estimate, without the offset.
    public static func adjust(observedKcal: Double, tdee: Int, currentOffsetKcal: Int) -> WeeklyAdjustment {
        let gap = observedKcal - Double(tdee + currentOffsetKcal)
        guard abs(gap) >= minimumGapKcal else {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .onTrack)
        }
        let half = UnitConverter.roundToStep(gap / 2, step: 10)
        let step = UnitConverter.roundHalfUpInt(min(max(half, -maximumWeeklyStepKcal), maximumWeeklyStepKcal))
        let offset = min(max(currentOffsetKcal + step, offsetRange.lowerBound), offsetRange.upperBound)
        return WeeklyAdjustment(offsetKcal: offset, reason: gap > 0 ? .expenditureHigher : .expenditureLower)
    }
}
