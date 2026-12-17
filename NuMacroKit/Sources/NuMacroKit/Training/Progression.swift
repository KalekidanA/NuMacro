// NuMacroKit/Sources/NuMacroKit/Training/Progression.swift — next load and reps for an exercise from what was logged.
import Foundation

public enum Progression {
    /// The next target for one exercise (plan 2.8 "Progression"), first matching line wins.
    ///
    /// Repeated and raised loads start from exactly what was logged. Rounding those to kg steps would
    /// turn 135 lb into 130 lb, and keep 55 lb dumbbells at 55 lb for good.
    ///
    /// - Parameters:
    ///   - history: Earlier sessions for this exercise, oldest first.
    ///   - experience: Sets the beginner start-load multiplier (1.0, 1.25 or 1.5).
    public static func next(
        exercise: Exercise,
        prescription: Prescription,
        history: [LoggedExercise],
        bodyWeightKg: Double,
        today: Date,
        isDeload: Bool,
        calendar: Calendar = .current,
        experience: Experience = .beginner
    ) -> SetTarget {
        let step = exercise.loadType.stepKg
        let normal = history.filter { !$0.isDeload }

        // 1. No history.
        guard !history.isEmpty else {
            return startTarget(
                exercise: exercise,
                prescription: prescription,
                bodyWeightKg: bodyWeightKg,
                experience: experience
            )
        }

        // A history with only deload sessions has no normal load to build on; treat it as a start.
        guard let lastNormal = normal.last else {
            return startTarget(
                exercise: exercise,
                prescription: prescription,
                bodyWeightKg: bodyWeightKg,
                experience: experience
            )
        }

        let lastLoad = lastNormal.sets.last(where: { $0.loadKg != nil })?.loadKg
        let normalSets = prescription.sets

        // 2. Deload: last normal load x 0.9, minReps, one set less.
        if isDeload {
            return SetTarget(
                loadKg: reducedLoad(lastLoad, by: 0.9, step: step),
                reps: prescription.minReps,
                sets: max(2, normalSets - 1)
            )
        }

        // 3. Last session 7 or more days ago (any session, deloads included, sets the date).
        if let lastDate = history.last?.date {
            let days = daysBetween(lastDate, and: today, calendar: calendar)
            if days >= 7 {
                let factor = days >= 28 ? 0.8 : 0.9
                return SetTarget(
                    loadKg: reducedLoad(lastLoad, by: factor, step: step),
                    reps: prescription.minReps,
                    sets: normalSets
                )
            }
        }

        // 4. Every set at or over maxReps, and RIR is nil or 1 or more.
        let sets = lastNormal.sets
        let allAtMax = !sets.isEmpty && sets.allSatisfy { $0.reps >= prescription.maxReps }
        let recoveryOK = lastNormal.rir == nil || (lastNormal.rir ?? 0) >= 1
        if allAtMax && recoveryOK {
            if step > 0, let lastLoad {
                return SetTarget(
                    loadKg: lastLoad + step,
                    reps: prescription.minReps,
                    sets: normalSets
                )
            }
            // Without a load, line 4 stays at maxReps.
            return SetTarget(loadKg: nil, reps: prescription.maxReps, sets: normalSets)
        }

        // 5. Any set under minReps in each of the last two normal sessions.
        if normal.count >= 2 {
            let lastTwo = normal.suffix(2)
            if lastTwo.allSatisfy({ session in
                session.sets.contains { $0.reps < prescription.minReps }
            }) {
                return SetTarget(
                    loadKg: reducedLoad(lastLoad, by: 0.9, step: step),
                    reps: prescription.minReps,
                    sets: normalSets
                )
            }
        }

        // 6. Any set under minReps in the last normal session.
        if sets.contains(where: { $0.reps < prescription.minReps }) {
            return SetTarget(
                loadKg: step > 0 ? lastLoad : nil,
                reps: prescription.minReps,
                sets: normalSets
            )
        }

        // 7. Same load, lowest reps of the last session plus one (5 seconds when timed), capped.
        let lowest = sets.map(\.reps).min() ?? prescription.minReps
        let increase = exercise.isTimed ? 5 : 1
        return SetTarget(
            loadKg: step > 0 ? lastLoad : nil,
            reps: min(lowest + increase, prescription.maxReps),
            sets: normalSets
        )
    }

    // MARK: - Helpers

    private static func startTarget(
        exercise: Exercise,
        prescription: Prescription,
        bodyWeightKg: Double,
        experience: Experience
    ) -> SetTarget {
        let step = exercise.loadType.stepKg
        guard step > 0 else {
            return SetTarget(loadKg: nil, reps: prescription.minReps, sets: prescription.sets)
        }
        let multiplier: Double
        switch experience {
        case .beginner: multiplier = 1.0
        case .returning: multiplier = 1.25
        case .experienced: multiplier = 1.5
        }
        let load = bodyWeightKg * exercise.startLoadFactor * multiplier
        return SetTarget(
            loadKg: roundedLoad(load, step: step),
            reps: prescription.minReps,
            sets: prescription.sets
        )
    }

    /// Scales a load and rounds it to the load step. Nil stays nil.
    private static func reducedLoad(_ load: Double?, by factor: Double, step: Double) -> Double? {
        guard let load, step > 0 else { return nil }
        return roundedLoad(load * factor, step: step)
    }

    /// Rounds to the nearest load step, halves up, and never goes under one step.
    private static func roundedLoad(_ load: Double, step: Double) -> Double {
        guard step > 0 else { return load }
        let steps = max(1, (load / step).rounded())
        return steps * step
    }

    private static func daysBetween(_ earlier: Date, and later: Date, calendar: Calendar) -> Int {
        let from = calendar.startOfDay(for: earlier)
        let to = calendar.startOfDay(for: later)
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }
}
