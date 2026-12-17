// NuMacroKit/Sources/NuMacroKit/Nutrition/Intake.swift — which logged days count, and how closely they followed the plan.
import Foundation

extension DayIntake {
    /// At least 60% of the day's target. Less is probably an unfinished log, so it counts neither way.
    public var isLogged: Bool {
        target.calories > 0 && kcal >= Double(target.calories) * 0.6
    }

    /// Within 10% or 150 kcal of the target, whichever is more.
    public var isNearCalories: Bool {
        let goal = Double(target.calories)
        return isLogged && abs(kcal - goal) <= max(goal * 0.1, 150)
    }

    /// At least 90% of the protein target.
    public var isProteinMet: Bool {
        isLogged && proteinGrams >= Double(target.proteinGrams) * 0.9
    }
}

public enum Intake {
    public static let minimumDaysForWeek = 5
    public static let minimumDaysForAdherence = 7

    /// The logged days among the `count` full days before `today`, since the plan started.
    /// Today never counts, because it isn't over yet.
    public static func loggedDays(
        _ days: [DayIntake],
        last count: Int,
        planStart: Date,
        today: Date,
        calendar: Calendar = .current
    ) -> [DayIntake] {
        let end = calendar.startOfDay(for: today)
        guard let windowStart = calendar.date(byAdding: .day, value: -count, to: end) else { return [] }
        let start = max(calendar.startOfDay(for: windowStart), calendar.startOfDay(for: planStart))
        return days.filter { $0.isLogged && $0.day >= start && $0.day < end }
    }

    /// Days near the calorie target in the last 7, scaled up from the logged ones.
    /// Nil with fewer than 5 logged days.
    public static func nearDaysLast7(
        _ days: [DayIntake], planStart: Date, today: Date, calendar: Calendar = .current
    ) -> Int? {
        let logged = loggedDays(days, last: 7, planStart: planStart, today: today, calendar: calendar)
        guard logged.count >= minimumDaysForWeek else { return nil }
        return UnitConverter.roundHalfUpInt(nearShare(logged) * 7)
    }

    /// Share of logged days near the calorie target over the last 28 days. Nil with fewer than 7 logged days.
    public static func adherence(
        _ days: [DayIntake], planStart: Date, today: Date, calendar: Calendar = .current
    ) -> Double? {
        let logged = loggedDays(days, last: 28, planStart: planStart, today: today, calendar: calendar)
        guard logged.count >= minimumDaysForAdherence else { return nil }
        return nearShare(logged)
    }

    private static func nearShare(_ logged: [DayIntake]) -> Double {
        Double(logged.filter(\.isNearCalories).count) / Double(logged.count)
    }
}
