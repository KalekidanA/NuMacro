// NuMacroKit/Sources/NuMacroKit/Energy/WeeklyAdjuster.swift — small weekly calorie offset changes based on observed weight rate and adherence.
import Foundation

/// Why the weekly adjuster changed (or did not change) the calorie offset.
public enum AdjusterReason: String, Codable, Sendable, CaseIterable {
    case alreadyAdjusted
    case needMoreWeighIns
    case eatThePlanFirst
    case movingWrongWay
    case progressingSlowly
    case progressingQuickly
    case maintainCorrection
    case onTrack
    case noRateData
    case invalidTarget
    case missingBodyWeight
    /// Calories already sit at a safety floor or doctor limit, so today's target stays the same.
    /// The returned offset can still differ from the current one and must be saved.
    case atSafeLimit
    /// Logged food and weight show a higher expenditure than estimated, so calories went up.
    case expenditureHigher
    /// The same, but lower, so calories went down.
    case expenditureLower

    /// True when this week's check is finished and should be saved. The others can be retried
    /// later in the same week, once there is more data.
    public var completesWeek: Bool {
        switch self {
        case .alreadyAdjusted, .needMoreWeighIns, .noRateData, .missingBodyWeight:
            return false
        case .eatThePlanFirst, .movingWrongWay, .progressingSlowly, .progressingQuickly,
             .maintainCorrection, .onTrack, .invalidTarget, .atSafeLimit,
             .expenditureHigher, .expenditureLower:
            return true
        }
    }
}

/// Result of one weekly adjustment check.
public struct WeeklyAdjustment: Sendable, Equatable {
    public let offsetKcal: Int
    public let reason: AdjusterReason

    public init(offsetKcal: Int, reason: AdjusterReason) {
        self.offsetKcal = offsetKcal
        self.reason = reason
    }
}

public enum WeeklyAdjuster {
    public static let gainOffsetRange = -300...600
    public static let lossOffsetRange = -600...300
    public static let maintainOffsetRange = -300...300

    /// Minimum weigh-ins in the last 7 days before the adjuster will act.
    public static let minimumWeighIns = 4
    /// Minimum adherent days in the last 7 before a change that adds food on a gain goal
    /// or removes food on a loss goal is allowed.
    public static let minimumAdherentDays = 5
    /// Maintain band: 0.1% of body weight per week.
    public static let maintainBandPercent = 0.1

    /// Computes the next weekly calorie offset.
    ///
    /// - Parameters:
    ///   - direction: `+1` gain, `-1` loss, `0` maintain.
    ///   - targetKgPerWeek: Planned weekly rate magnitude (sign is ignored; `direction` sets the sign).
    ///   - actualKgPerWeek: Observed weekly rate from the trend line, signed (negative = losing). Pass `nil` when no rate is available.
    ///   - weighInsLast7Days: Number of weigh-ins in the last 7 days.
    ///   - adherentDaysLast7: Days near the calorie target in the last 7, or `nil` if intake is not tracked.
    ///   - currentOffsetKcal: Current offset applied to the calorie target.
    ///   - weekIndex: Current week number.
    ///   - lastAdjustedWeekIndex: Week number of the last adjustment, or `nil` if never adjusted.
    ///   - bodyWeightKg: Current body weight. Needed for maintain goals; on other goals, rates within the
    ///     maintain band of the target count as on track, so tiny targets don't react to noise.
    public static func adjust(
        direction: Int,
        targetKgPerWeek: Double,
        actualKgPerWeek: Double?,
        weighInsLast7Days: Int,
        adherentDaysLast7: Int? = nil,
        currentOffsetKcal: Int,
        weekIndex: Int,
        lastAdjustedWeekIndex: Int?,
        bodyWeightKg: Double? = nil
    ) -> WeeklyAdjustment {
        if let last = lastAdjustedWeekIndex, weekIndex <= last {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .alreadyAdjusted)
        }
        if weighInsLast7Days < minimumWeighIns {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .needMoreWeighIns)
        }
        guard let actual = actualKgPerWeek else {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .noRateData)
        }

        if direction == 0 {
            return adjustMaintain(
                actualKgPerWeek: actual,
                currentOffsetKcal: currentOffsetKcal,
                bodyWeightKg: bodyWeightKg
            )
        }

        let targetMagnitude = abs(targetKgPerWeek)
        guard targetMagnitude > 0 else {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .invalidTarget)
        }

        let goalDirection = direction > 0 ? 1 : -1
        let towardGoalRate = actual * Double(goalDirection)
        let progress = towardGoalRate / targetMagnitude

        if let weight = bodyWeightKg,
           abs(towardGoalRate - targetMagnitude) <= weight * maintainBandPercent / 100 {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .onTrack)
        }

        let stepKcal: Int
        let reason: AdjusterReason
        if towardGoalRate < 0 {
            // Moving the wrong way: nudge 150 kcal toward the goal.
            stepKcal = 150
            reason = .movingWrongWay
        } else if progress < 0.5 {
            stepKcal = 100
            reason = .progressingSlowly
        } else if progress > 1.5 {
            stepKcal = -100
            reason = .progressingQuickly
        } else {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .onTrack)
        }

        // Positive delta means more food, negative means less.
        let delta = stepKcal * goalDirection

        // Adherence gate: don't add food on a gain goal or remove food on a loss goal
        // when the user has not been eating the plan.
        if let adherent = adherentDaysLast7, adherent < minimumAdherentDays, delta * goalDirection > 0 {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .eatThePlanFirst)
        }

        let range = goalDirection > 0 ? gainOffsetRange : lossOffsetRange
        let newOffset = limited(currentOffsetKcal + delta, to: range, from: currentOffsetKcal)
        return WeeklyAdjustment(offsetKcal: newOffset, reason: reason)
    }

    private static func adjustMaintain(
        actualKgPerWeek actual: Double,
        currentOffsetKcal: Int,
        bodyWeightKg: Double?
    ) -> WeeklyAdjustment {
        guard let weight = bodyWeightKg, weight > 0 else {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .missingBodyWeight)
        }
        let band = weight * maintainBandPercent / 100
        guard abs(actual) > band else {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .onTrack)
        }
        // Counteract the drift: gaining too fast -> eat less; losing too fast -> eat more.
        let delta = actual > 0 ? -100 : 100
        let newOffset = limited(currentOffsetKcal + delta, to: maintainOffsetRange, from: currentOffsetKcal)
        return WeeklyAdjustment(offsetKcal: newOffset, reason: .maintainCorrection)
    }

    /// `ExpenditureEstimator` may have moved the current offset past these narrower ranges. It then stays
    /// where it is at most, so the limit never turns a raise into a cut or the other way round.
    private static func limited(_ offset: Int, to range: ClosedRange<Int>, from current: Int) -> Int {
        min(max(offset, min(range.lowerBound, current)), max(range.upperBound, current))
    }
}
