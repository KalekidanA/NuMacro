// NuMacroKit/Sources/NuMacroKit/Training/PersonalRecords.swift — estimated one-rep max and new personal records.
import Foundation

public enum PersonalRecords {
    /// Epley estimate: load x (1 + reps / 30), only for 1 to 12 reps with a load. Rounded to one decimal.
    public static func estimatedOneRepMax(loadKg: Double?, reps: Int) -> Double? {
        guard let loadKg, loadKg > 0, (1...12).contains(reps) else { return nil }
        let value = loadKg * (1 + Double(reps) / 30)
        return (value * 10).rounded() / 10
    }

    /// Records set by `sessions` compared with every earlier session in `previous`
    /// (plan 2.8 "Records").
    ///
    /// Loaded exercises compare estimated one-rep max. Bodyweight exercises compare the most reps
    /// in one set. Only a value above every earlier session counts, and the first session of an
    /// exercise never does.
    public static func new(
        in sessions: [LoggedExercise],
        previous: [LoggedExercise]
    ) -> [PersonalRecord] {
        var history = previous
        var records: [PersonalRecord] = []

        for session in sessions {
            let earlier = history.filter { $0.exerciseID == session.exerciseID }
            if !earlier.isEmpty, let current = performance(in: session) {
                let priorValues = earlier.compactMap { value(of: $0, kind: current.kind) }
                // Nothing comparable yet (for example only sets over 12 reps) means there is nothing to beat.
                if let priorBest = priorValues.max(), current.value > priorBest {
                    records.append(
                        PersonalRecord(
                            exerciseID: session.exerciseID,
                            kind: current.kind,
                            value: current.value,
                            previous: priorBest
                        )
                    )
                }
            }
            history.append(session)
        }
        return records
    }

    // MARK: - Helpers

    /// The recordable performance of one session: estimated max when a load is logged,
    /// otherwise the most reps in one bodyweight set.
    private static func performance(in session: LoggedExercise) -> (kind: PersonalRecord.Kind, value: Double)? {
        let loadedSets = session.sets.filter { ($0.loadKg ?? 0) > 0 }
        if !loadedSets.isEmpty {
            let estimates = loadedSets.compactMap {
                estimatedOneRepMax(loadKg: $0.loadKg, reps: $0.reps)
            }
            guard let best = estimates.max() else { return nil }
            return (.estimatedMax, best)
        }
        let bodyweightSets = session.sets.filter { ($0.loadKg ?? 0) <= 0 }
        guard let reps = bodyweightSets.map(\.reps).max(), reps > 0 else { return nil }
        return (.reps, Double(reps))
    }

    private static func value(of session: LoggedExercise, kind: PersonalRecord.Kind) -> Double? {
        switch kind {
        case .estimatedMax:
            return session.sets.compactMap {
                estimatedOneRepMax(loadKg: $0.loadKg, reps: $0.reps)
            }.max()
        case .reps:
            let reps = session.sets.filter { ($0.loadKg ?? 0) <= 0 }.map(\.reps).max()
            guard let reps, reps > 0 else { return nil }
            return Double(reps)
        }
    }
}
