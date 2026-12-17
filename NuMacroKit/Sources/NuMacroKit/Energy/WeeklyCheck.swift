// NuMacroKit/Sources/NuMacroKit/Energy/WeeklyCheck.swift — runs the weekly check from a profile, weigh-ins and logged food.
import Foundation

public enum WeeklyCheck {
    /// Whole weeks since the plan started (0 in the first week).
    public static func weekIndex(startDate: Date, today: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: startDate)
        let day = calendar.startOfDay(for: today)
        return max(0, (calendar.dateComponents([.day], from: start, to: day).day ?? 0) / 7)
    }

    /// The app's entry point for the weekly check. Only weigh-ins since the plan started count,
    /// so weight history imported from Apple Health can't trigger a change.
    /// With 10 logged days in the last 14 it learns from real intake, otherwise from weight only.
    /// Save the result only when `reason.completesWeek` is true.
    public static func run(
        profile: UserProfile,
        samples: [WeightSample],
        currentOffsetKcal: Int,
        lastAdjustedWeekIndex: Int?,
        intake: [DayIntake] = [],
        today: Date,
        calendar: Calendar = .current
    ) -> WeeklyAdjustment {
        let start = calendar.startOfDay(for: profile.startDate)
        let todayStart = calendar.startOfDay(for: today)
        let planSamples = samples.filter {
            let day = calendar.startOfDay(for: $0.date)
            return day >= start && day <= todayStart
        }
        let recentStart = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
        let recentDays = TrendWeight.dailyAverages(from: planSamples, calendar: calendar)
            .filter { $0.date >= recentStart }
            .count
        let weight = TrendWeight.latest(from: planSamples, calendar: calendar)?.kg ?? profile.startWeightKg

        func targets(offset: Int) -> Targets {
            Targets.make(profile: profile, weightKg: weight, offsetKcal: offset, on: today, calendar: calendar)
        }
        let current = targets(offset: currentOffsetKcal)
        let week = weekIndex(startDate: profile.startDate, today: today, calendar: calendar)
        let rate = RateOfChange.observed(samples: planSamples, calendar: calendar)?.kgPerWeek

        if week > lastAdjustedWeekIndex ?? -1, recentDays >= WeeklyAdjuster.minimumWeighIns, let rate,
           let observed = ExpenditureEstimator.observedKcal(
               intake: intake, kgPerWeek: rate, planStart: start, today: today, calendar: calendar
           ) {
            let learned = ExpenditureEstimator.adjust(
                observedKcal: observed, tdee: current.tdee, currentOffsetKcal: currentOffsetKcal
            )
            // The offset is measured, not pushed, so it is kept even while a limit holds calories still.
            if learned.reason != .onTrack, targets(offset: learned.offsetKcal).calories == current.calories {
                return WeeklyAdjustment(offsetKcal: learned.offsetKcal, reason: .atSafeLimit)
            }
            return learned
        }

        let direction = profile.goal.direction
        // A limit can cancel the planned change entirely; then the target is 0 and nothing is adjusted.
        let target = max(0, current.plannedKgPerWeek * Double(direction))

        let result = WeeklyAdjuster.adjust(
            direction: direction,
            targetKgPerWeek: target,
            actualKgPerWeek: rate,
            weighInsLast7Days: recentDays,
            adherentDaysLast7: Intake.nearDaysLast7(
                intake, planStart: start, today: today, calendar: calendar
            ),
            currentOffsetKcal: currentOffsetKcal,
            weekIndex: week,
            lastAdjustedWeekIndex: lastAdjustedWeekIndex,
            bodyWeightKg: weight
        )

        let changesNothing = result.offsetKcal != currentOffsetKcal
            && targets(offset: result.offsetKcal).calories == current.calories
        // Easing off while a limit holds calories still: keep the correction, so repeated weeks
        // add up and calories move once they clear the limit. Pushing harder would only wind up.
        if changesNothing && result.reason == .progressingQuickly {
            return WeeklyAdjustment(offsetKcal: result.offsetKcal, reason: .atSafeLimit)
        }
        if result.reason == .invalidTarget || changesNothing {
            return WeeklyAdjustment(offsetKcal: currentOffsetKcal, reason: .atSafeLimit)
        }
        return result
    }
}
