// NuMacroKit/Sources/NuMacroKit/Training/ProgramBuilder.swift — turns a profile and the catalog into a weekly program.
import Foundation

public enum ProgramBuilder {
    /// Builds the program for a profile from the split templates and the catalog (plan 2.8 "Building a day").
    /// `swaps` maps an exercise id to the id the user chose; a swap to an exercise that isn't allowed is ignored.
    public static func make(
        profile: UserProfile,
        catalog: [Exercise],
        swaps: [String: String] = [:]
    ) -> Program {
        let template = SplitTemplate.choose(
            goal: profile.goal,
            experience: profile.experience,
            days: profile.trainingDaysPerWeek
        )
        let allowed = ExerciseFilter.allowed(catalog, for: profile)
        let rankedByPattern = group(allowed, by: \.pattern)
        let rankedByMuscle = group(allowed, by: \.primary)
        let allowedByID = reduceByID(allowed)
        let slotCount = slotCount(for: profile)

        var patternUses: [MovementPattern: Int] = [:]
        var days: [ProgramDay] = []

        for (dayIndex, kind) in template.days.enumerated() {
            var usedToday: Set<String> = []
            var planned: [PlannedExercise] = []

            for pattern in kind.slots.prefix(slotCount) {
                let occurrence = patternUses[pattern, default: 0]
                patternUses[pattern] = occurrence + 1

                let choice = pick(
                    from: rankedByPattern[pattern] ?? [],
                    start: occurrence,
                    usedToday: usedToday,
                    allowedByID: allowedByID,
                    swaps: swaps
                ) ?? fallbackChoice(
                    for: pattern,
                    rankedByMuscle: rankedByMuscle,
                    usedToday: usedToday,
                    allowedByID: allowedByID,
                    swaps: swaps
                )

                guard let choice else { continue }
                usedToday.insert(choice.id)
                planned.append(
                    PlannedExercise(
                        exerciseID: choice.id,
                        prescription: prescription(for: choice, profile: profile)
                    )
                )
            }

            days.append(ProgramDay(index: dayIndex, kind: kind, exercises: planned))
        }

        return Program(split: template.split, days: days)
    }

    /// Allowed exercises of the same pattern, best ranked first, at most five.
    public static func alternatives(
        to exercise: Exercise,
        profile: UserProfile,
        catalog: [Exercise]
    ) -> [Exercise] {
        ExerciseFilter.allowed(catalog, for: profile)
            .filter { $0.pattern == exercise.pattern && $0.id != exercise.id }
            .sorted(by: ranksBefore)
            .prefix(5)
            .map { $0 }
    }

    // MARK: - Choosing exercises

    /// Session minutes / 10 rounded down, from 3 to 8; a doctor's session limit wins.
    private static func slotCount(for profile: UserProfile) -> Int {
        let minutes = min(profile.sessionMinutes, profile.doctorLimits.maxSessionMinutes ?? profile.sessionMinutes)
        return min(max(minutes / 10, 3), 8)
    }

    /// Cycles through the ranked list starting at `start`, skipping exercises already used today,
    /// and applies the user's swap when its target is allowed and still free today.
    private static func pick(
        from ranked: [Exercise],
        start: Int,
        usedToday: Set<String>,
        allowedByID: [String: Exercise],
        swaps: [String: String]
    ) -> Exercise? {
        guard !ranked.isEmpty else { return nil }
        let count = ranked.count
        let first = ((start % count) + count) % count
        for offset in 0..<count {
            let candidate = ranked[(first + offset) % count]
            guard !usedToday.contains(candidate.id) else { continue }
            return swapped(candidate, usedToday: usedToday, allowedByID: allowedByID, swaps: swaps)
        }
        return nil
    }

    /// When the pattern has nothing left, use the best unused exercise with the same primary muscle.
    private static func fallbackChoice(
        for pattern: MovementPattern,
        rankedByMuscle: [MuscleGroup: [Exercise]],
        usedToday: Set<String>,
        allowedByID: [String: Exercise],
        swaps: [String: String]
    ) -> Exercise? {
        for muscle in pattern.fallbackMuscles {
            if let choice = pick(
                from: rankedByMuscle[muscle] ?? [],
                start: 0,
                usedToday: usedToday,
                allowedByID: allowedByID,
                swaps: swaps
            ) {
                return choice
            }
        }
        return nil
    }

    private static func swapped(
        _ exercise: Exercise,
        usedToday: Set<String>,
        allowedByID: [String: Exercise],
        swaps: [String: String]
    ) -> Exercise {
        guard let targetID = swaps[exercise.id],
              let target = allowedByID[targetID],
              !usedToday.contains(target.id)
        else { return exercise }
        return target
    }

    private static func group<T: Hashable>(_ exercises: [Exercise], by key: KeyPath<Exercise, T>) -> [T: [Exercise]] {
        var result: [T: [Exercise]] = [:]
        for exercise in exercises.sorted(by: ranksBefore) {
            result[exercise[keyPath: key], default: []].append(exercise)
        }
        return result
    }

    private static func reduceByID(_ exercises: [Exercise]) -> [String: Exercise] {
        var result: [String: Exercise] = [:]
        for exercise in exercises where result[exercise.id] == nil {
            result[exercise.id] = exercise
        }
        return result
    }

    /// Ranking within a pattern: priority, then id.
    private static func ranksBefore(_ a: Exercise, _ b: Exercise) -> Bool {
        if a.priority != b.priority { return a.priority < b.priority }
        return a.id < b.id
    }

    // MARK: - Prescription

    /// From the 2.8 prescription table, first matching row from the bottom.
    /// The first-14-days beginner reduction needs today's date, so it lives in the app layer.
    private static func prescription(for exercise: Exercise, profile: UserProfile) -> Prescription {
        let base: Prescription
        if exercise.isTimed {
            base = Prescription(sets: 3, minReps: 20, maxReps: 60, targetRIR: nil, restSeconds: 60)
        } else if exercise.loadType == .bodyweight || exercise.loadType == .band {
            base = Prescription(sets: 3, minReps: 8, maxReps: 20, targetRIR: 2, restSeconds: 90)
        } else if !exercise.isCompound {
            base = Prescription(sets: 3, minReps: 10, maxReps: 15, targetRIR: 2, restSeconds: 75)
        } else if profile.goal == .strength {
            base = Prescription(sets: 4, minReps: 3, maxReps: 6, targetRIR: 2, restSeconds: 180)
        } else {
            base = Prescription(sets: 3, minReps: 6, maxReps: 10, targetRIR: 2, restSeconds: 120)
        }

        var sets = base.sets
        let cutsNonCompound = profile.goal == .loseFat
            && (profile.pace == .faster || profile.experience == .experienced)
        if !exercise.isCompound && cutsNonCompound {
            sets -= 1
        }
        return Prescription(
            sets: max(sets, 2),
            minReps: base.minReps,
            maxReps: base.maxReps,
            targetRIR: base.targetRIR,
            restSeconds: base.restSeconds
        )
    }
}
