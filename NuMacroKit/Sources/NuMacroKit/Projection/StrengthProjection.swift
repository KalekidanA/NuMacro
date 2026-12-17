// NuMacroKit/Sources/NuMacroKit/Projection/StrengthProjection.swift — three-path strength lines for the main lift of each big pattern.
import Foundation

/// One session's best estimated max, placed on the chart's week axis.
public struct StrengthSession: Equatable, Sendable {
    /// Weeks since the lift's first session.
    public let week: Double
    public let estimatedMaxKg: Double

    public init(week: Double, estimatedMaxKg: Double) {
        self.week = week
        self.estimatedMaxKg = estimatedMaxKg
    }
}

/// The main lift of one movement pattern: its three projected lines and what was logged.
public struct StrengthLift: Equatable, Sendable, Identifiable {
    public let exerciseID: String
    public let pattern: MovementPattern
    /// Estimated max in kg, one point per week.
    public let points: [ThreePathPoint]
    /// Oldest first, never empty. Deload sessions are left out, because they are light on purpose.
    public let sessions: [StrengthSession]

    public var id: String { exerciseID }

    public init(exerciseID: String, pattern: MovementPattern, points: [ThreePathPoint], sessions: [StrengthSession]) {
        self.exerciseID = exerciseID
        self.pattern = pattern
        self.points = points
        self.sessions = sessions
    }
}

public enum StrengthProjection {
    /// The big patterns that get a strength line, in the order they are shown.
    public static let mainPatterns: [MovementPattern] = [
        .squat, .hinge, .horizontalPush, .verticalPush, .horizontalPull, .verticalPull
    ]
    /// Sessions and days needed before the observed rate counts.
    public static let minimumSessions = 3
    public static let minimumObservedDays = 14
    /// Gains come at the full rate for this many weeks, then at half of it.
    static let fastWeeks = 12.0

    // MARK: Adherence

    /// Share of planned workouts done, 0 to 1, counted from the first workout since the plan started.
    /// Nil in the first 7 days, when one workout more or less would swing it too much.
    public static func adherence(
        workouts: [Date],
        planStart: Date,
        workoutsPerWeek: Int,
        today: Date,
        calendar: Calendar = .current
    ) -> Double? {
        let start = calendar.startOfDay(for: planStart)
        let end = calendar.startOfDay(for: today)
        let days = workouts.map { calendar.startOfDay(for: $0) }.filter { $0 >= start && $0 <= end }
        guard workoutsPerWeek > 0, let first = days.min() else { return nil }
        let elapsed = daysBetween(first, end, calendar)
        guard elapsed >= 7 else { return nil }
        let planned = Double(workoutsPerWeek) * Double(elapsed) / 7
        return min(Double(days.count) / planned, 1)
    }

    // MARK: Lifts

    /// The app's entry point: at most one lift per main pattern, only those logged with a load since the plan started.
    ///
    /// - Parameters:
    ///   - logs: Every logged exercise from finished workouts.
    ///   - currentIDs: Exercises in the current program. They win over lifts the user swapped away from.
    public static func make(
        profile: UserProfile,
        logs: [LoggedExercise],
        catalog: [Exercise],
        currentIDs: Set<String>,
        adherence: Double?,
        today: Date,
        calendar: Calendar = .current
    ) -> [StrengthLift] {
        let start = calendar.startOfDay(for: profile.startDate)
        let end = calendar.startOfDay(for: today)
        var resultsByID: [String: [(day: Date, maxKg: Double)]] = [:]
        for log in logs.sorted(by: { $0.date < $1.date }) where !log.isDeload {
            let day = calendar.startOfDay(for: log.date)
            guard day >= start, day <= end, let best = bestEstimate(log) else { continue }
            resultsByID[log.exerciseID, default: []].append((day, best))
        }

        return mainPatterns.compactMap { pattern in
            let candidates = catalog.compactMap { exercise -> (id: String, results: [(day: Date, maxKg: Double)])? in
                guard exercise.pattern == pattern, let results = resultsByID[exercise.id] else { return nil }
                return (exercise.id, results)
            }
            // In the program first, then the most sessions, then the one started first, so the choice stays put.
            let main = candidates.min { a, b in
                let aIsCurrent = currentIDs.contains(a.id)
                if aIsCurrent != currentIDs.contains(b.id) { return aIsCurrent }
                if a.results.count != b.results.count { return a.results.count > b.results.count }
                if a.results[0].day != b.results[0].day { return a.results[0].day < b.results[0].day }
                return a.id < b.id
            }
            guard let main else { return nil }
            let firstDay = main.results[0].day
            let sessions = main.results.map {
                StrengthSession(week: Double(daysBetween(firstDay, $0.day, calendar)) / 7, estimatedMaxKg: $0.maxKg)
            }
            let elapsedWeeks = (daysBetween(firstDay, end, calendar) + 6) / 7
            return StrengthLift(
                exerciseID: main.id,
                pattern: pattern,
                points: project(
                    startKg: main.results[0].maxKg,
                    weeks: max(Int(fastWeeks), elapsedWeeks),
                    fullRate: weeklyRate(experience: profile.experience, goal: profile.goal),
                    adherence: adherence,
                    observedKgPerWeek: observedRate(sessions)
                ),
                sessions: sessions
            )
        }
    }

    /// Expected gain per week as a share of the starting max, with every workout done.
    /// Half of it while losing fat, because a calorie deficit slows strength gains.
    public static func weeklyRate(experience: Experience, goal: Goal) -> Double {
        let rate = switch experience {
        case .beginner: 0.015
        case .returning: 0.0125
        case .experienced: 0.005
        }
        return goal == .loseFat ? rate / 2 : rate
    }

    /// Three weekly lines from week 0 through `weeks`. Without a change in habits, strength stays flat.
    /// Your pace mixes adherence and the observed rate like the weight chart does. It stays between
    /// minus one and two times the full plan, because the first weeks partly show someone finding the right load.
    static func project(
        startKg: Double,
        weeks: Int,
        fullRate: Double,
        adherence: Double?,
        observedKgPerWeek: Double?
    ) -> [ThreePathPoint] {
        let full = startKg * fullRate
        let pace: Double
        if let adherence {
            let planned = full * min(max(adherence, 0), 1)
            pace = observedKgPerWeek.map { (planned + $0) / 2 } ?? planned
        } else {
            pace = observedKgPerWeek ?? full
        }
        let limitedPace = min(max(pace, -full), 2 * full)
        return (0...max(weeks, 0)).map { week in
            let effective = min(Double(week), fastWeeks) + max(Double(week) - fastWeeks, 0) / 2
            return ThreePathPoint(
                week: week,
                noChangeKg: startKg,
                yourPaceKg: startKg + limitedPace * effective,
                fullPlanKg: startKg + full * effective
            )
        }
    }

    // MARK: Helpers

    private static func bestEstimate(_ log: LoggedExercise) -> Double? {
        log.sets.compactMap { PersonalRecords.estimatedOneRepMax(loadKg: $0.loadKg, reps: $0.reps) }.max()
    }

    /// Least-squares slope in kg per week.
    private static func observedRate(_ sessions: [StrengthSession]) -> Double? {
        guard sessions.count >= minimumSessions, let first = sessions.first, let last = sessions.last,
              (last.week - first.week) * 7 >= Double(minimumObservedDays) else { return nil }
        let count = Double(sessions.count)
        let meanX = sessions.map(\.week).reduce(0, +) / count
        let meanY = sessions.map(\.estimatedMaxKg).reduce(0, +) / count
        let spread = sessions.map { ($0.week - meanX) * ($0.week - meanX) }.reduce(0, +)
        guard spread > 0 else { return nil }
        return sessions.map { ($0.week - meanX) * ($0.estimatedMaxKg - meanY) }.reduce(0, +) / spread
    }

    private static func daysBetween(_ from: Date, _ to: Date, _ calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }
}
