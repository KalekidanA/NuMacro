// NuMacroKit/Sources/NuMacroKit/Body/GoalReached.swift — detects that trend weight has reached the goal weight.
import Foundation

/// The facts behind "goal reached". Nothing changes by itself: the user picks what comes next.
public struct GoalReached: Sendable, Equatable {
    public let goalKg: Double
    public let trendKg: Double
    /// Signed change since the plan started.
    public let changeKg: Double
    /// False when losing more would go under a healthy weight for the user's height.
    public let canKeepGoing: Bool

    public init(goalKg: Double, trendKg: Double, changeKg: Double, canKeepGoing: Bool) {
        self.goalKg = goalKg
        self.trendKg = trendKg
        self.changeKg = changeKg
        self.canKeepGoing = canKeepGoing
    }

    /// Weigh-in days needed since the plan started, so one odd reading never counts as reaching the goal.
    public static let minimumWeighInDays = 3
    /// Weights show one decimal, so a trend that reads the same as the goal counts as there.
    static let toleranceKg = 0.05

    /// The lowest healthy weight for a height: BMI 18.5.
    public static func minimumHealthyKg(heightCm: Double) -> Double {
        18.5 * pow(heightCm / 100, 2)
    }

    /// The app's entry point. Nil while the goal weight isn't reached yet, there is none to reach,
    /// or the user already chose to keep going past it.
    public static func check(
        profile: UserProfile,
        samples: [WeightSample],
        today: Date,
        calendar: Calendar = .current
    ) -> GoalReached? {
        let direction = Double(profile.goal.direction)
        let minimumKg = minimumHealthyKg(heightCm: profile.heightCm)
        // Losing fat without a goal weight stops at the lowest healthy weight.
        guard direction != 0, let goal = profile.targetWeightKg ?? (direction < 0 ? minimumKg : nil)
        else { return nil }

        let start = calendar.startOfDay(for: profile.startDate)
        let end = calendar.startOfDay(for: today)
        let planDays = TrendWeight.dailyAverages(from: samples, calendar: calendar)
            .filter { $0.date >= start && $0.date <= end }
        guard planDays.count >= minimumWeighInDays,
              let trend = TrendWeight.latest(from: samples, calendar: calendar)?.kg,
              (trend - goal) * direction >= -toleranceKg else { return nil }

        let canKeepGoing = direction > 0 || trend > minimumKg + toleranceKg
        if canKeepGoing, profile.keptGoingPastKg == goal { return nil }
        return GoalReached(
            goalKg: goal,
            trendKg: trend,
            changeKg: trend - profile.startWeightKg,
            canKeepGoing: canKeepGoing
        )
    }
}
