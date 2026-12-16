// NuMacroKit/Sources/NuMacroKit/Energy/GoalRate.swift — safe weekly body-weight change rate and the daily calorie change it implies.
import Foundation

public enum GoalRate {
    /// Weekly change magnitude as a percentage of body weight (direction comes from `goal.direction`).
    public static func weeklyPercent(goal: Goal, pace: Pace, experience: Experience) -> Double {
        let paceMultiplier: Double
        switch pace {
        case .slower: paceMultiplier = 0.75
        case .standard: paceMultiplier = 1.0
        case .faster: paceMultiplier = 1.25
        }

        switch goal {
        case .loseFat:
            switch pace {
            case .slower: return 0.5
            case .standard: return 0.75
            case .faster: return 1.0
            }
        case .buildMuscle:
            let base: Double
            switch experience {
            case .beginner: base = 0.5
            case .returning: base = 0.4
            case .experienced: base = 0.25
            }
            return base * paceMultiplier
        case .strength:
            return 0.1 * paceMultiplier
        case .recomp, .maintain:
            return 0
        }
    }

    /// The rate for a full profile. Lean users lose fat at 0.5% at most, to protect muscle.
    public static func weeklyPercent(profile: UserProfile) -> Double {
        let percent = weeklyPercent(goal: profile.goal, pace: profile.pace, experience: profile.experience)
        guard profile.goal == .loseFat, let bodyFat = profile.bodyFatPercent else { return percent }
        let leanThreshold: Double = profile.sex == .male ? 12 : 20
        return bodyFat <= leanThreshold ? min(percent, 0.5) : percent
    }

    /// Daily calorie change in kcal needed for `weightKg` at `weeklyPercent`.
    /// Surpluses are clamped to +100...+500, deficits to -1000...0.
    public static func dailyChangeKcal(weightKg: Double, weeklyPercent: Double, goal: Goal) -> Double {
        let raw = weightKg * weeklyPercent / 100 * 7700 / 7 * Double(goal.direction)
        switch goal.direction {
        case 1:
            return min(max(raw, 100), 500)
        case -1:
            return min(max(raw, -1000), 0)
        default:
            return 0
        }
    }
}
