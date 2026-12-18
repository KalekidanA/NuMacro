// NuMacroKit/Sources/NuMacroKit/Training/WeeklyMuscleSummary.swift — how much each muscle was trained this week.
import Foundation

/// One workout as the weekly muscle summary sees it. Only workouts with a finished date count.
public struct WorkoutLog: Codable, Sendable, Equatable {
    public let startedAt: Date
    /// Nil while the workout is still running.
    public let finishedAt: Date?
    /// Only exercises with at least one logged set.
    public let logged: [LoggedExercise]

    public init(startedAt: Date, finishedAt: Date?, logged: [LoggedExercise]) {
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.logged = logged
    }
}

/// Weekly training sets per muscle group, Monday to Sunday, with a level and up to three short lines.
public struct WeeklyMuscleSummary: Sendable, Equatable {
    public enum Level: String, Codable, Sendable, CaseIterable {
        case none, light, building, onTarget, above
    }

    /// Weekly target from plan 2.8: 8 sets is the start of the on-target range.
    public static let targetSets = 8.0
    private static let onTargetRange = 8.0...20.0

    /// Sets per muscle group. Every group is present, 0 when not trained.
    public let sets: [MuscleGroup: Double]
    /// Level per muscle group. Every group is present.
    public let levels: [MuscleGroup: Level]
    /// At most 3 coaching lines: on target, furthest under target, then untouched planned groups.
    public let lines: [String]

    public init(sets: [MuscleGroup: Double], levels: [MuscleGroup: Level], lines: [String]) {
        self.sets = sets
        self.levels = levels
        self.lines = lines
    }

    public static func make(
        workouts: [WorkoutLog],
        catalog: [Exercise],
        plan: Program,
        today: Date,
        calendar: Calendar = .current
    ) -> WeeklyMuscleSummary {
        let week = mondayToSunday(containing: today, calendar: calendar)
        var exercisesByID: [String: Exercise] = [:]
        for exercise in catalog where exercisesByID[exercise.id] == nil {
            exercisesByID[exercise.id] = exercise
        }

        var totals = Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { ($0, 0.0) })
        for workout in workouts {
            guard let finishedAt = workout.finishedAt,
                  finishedAt >= week.start, finishedAt < week.end else { continue }
            for logged in workout.logged {
                guard let exercise = exercisesByID[logged.exerciseID] else { continue }
                let count = Double(logged.sets.count)
                guard count > 0 else { continue }
                totals[exercise.primary, default: 0] += count
                for secondary in exercise.secondary {
                    totals[secondary, default: 0] += count * 0.5
                }
            }
        }

        var levels: [MuscleGroup: Level] = [:]
        for group in MuscleGroup.allCases {
            levels[group] = level(for: totals[group] ?? 0)
        }

        let planned = plannedGroups(plan: plan, exercisesByID: exercisesByID)
        var lines: [String] = []

        for group in MuscleGroup.allCases where levels[group] == .onTarget && lines.count < 3 {
            lines.append("\(name(group)): \(setsText(totals[group] ?? 0)) sets, on target")
        }

        let underTarget = planned
            .filter { (totals[$0] ?? 0) > 0 && (totals[$0] ?? 0) < targetSets }
            .min { (totals[$0] ?? 0) < (totals[$1] ?? 0) }
        if let group = underTarget, lines.count < 3 {
            lines.append("\(name(group)): \(setsText(totals[group] ?? 0)) of \(setsText(targetSets)) sets so far")
        }

        let untouched = planned.filter { (totals[$0] ?? 0) == 0 }
        if !untouched.isEmpty, lines.count < 3 {
            let names = untouched.enumerated().map { index, group in
                index == 0 ? name(group) : group.rawValue
            }
            lines.append("\(joined(names)) not trained yet this week")
        }

        return WeeklyMuscleSummary(sets: totals, levels: levels, lines: lines)
    }

    public static func level(for sets: Double) -> Level {
        if sets <= 0 { return .none }
        if sets < 4 { return .light }
        if sets < 8 { return .building }
        if sets <= 20 { return .onTarget }
        return .above
    }

    /// The half-open week [Monday 00:00, next Monday 00:00) in the given calendar.
    private static func mondayToSunday(containing today: Date, calendar: Calendar) -> (start: Date, end: Date) {
        let startOfDay = calendar.startOfDay(for: today)
        let weekday = calendar.component(.weekday, from: startOfDay)
        // Calendar weekday: Sunday 1, Monday 2, ... Saturday 7.
        let daysSinceMonday = (weekday + 5) % 7
        let start = calendar.date(byAdding: .day, value: -daysSinceMonday, to: startOfDay) ?? startOfDay
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start.addingTimeInterval(7 * 86_400)
        return (start, end)
    }

    private static func plannedGroups(plan: Program, exercisesByID: [String: Exercise]) -> [MuscleGroup] {
        var seen: Set<MuscleGroup> = []
        for day in plan.days {
            for planned in day.exercises {
                guard let exercise = exercisesByID[planned.exerciseID] else { continue }
                seen.insert(exercise.primary)
                for secondary in exercise.secondary { seen.insert(secondary) }
            }
        }
        return MuscleGroup.allCases.filter { seen.contains($0) }
    }

    private static func name(_ group: MuscleGroup) -> String {
        group.rawValue.prefix(1).uppercased() + group.rawValue.dropFirst()
    }

    private static func setsText(_ value: Double) -> String {
        if value == value.rounded() { return String(Int(value)) }
        return String(format: "%.1f", value)
    }

    private static func joined(_ names: [String]) -> String {
        if names.count <= 1 { return names.first ?? "" }
        if names.count == 2 { return "\(names[0]) and \(names[1])" }
        return names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "")
    }
}
