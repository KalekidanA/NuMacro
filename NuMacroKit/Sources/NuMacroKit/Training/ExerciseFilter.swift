// NuMacroKit/Sources/NuMacroKit/Training/ExerciseFilter.swift — which catalog exercises a profile may do, in the order of plan 2.8.
import Foundation

public enum ExerciseFilter {
    /// Exercises the profile can do: equipment, experience, injuries, then doctor limits.
    /// The catalog order is kept.
    public static func allowed(_ catalog: [Exercise], for profile: UserProfile) -> [Exercise] {
        catalog.filter { exercise in
            guard exercise.equipment.contains(profile.equipment) else { return false }
            guard experienceRank(exercise.minExperience) <= experienceRank(profile.experience) else { return false }
            guard !exercise.avoidFor.contains(where: profile.injuries.contains) else { return false }
            if profile.doctorLimits.avoidHeavyLifting && exercise.isHeavy { return false }
            if profile.doctorLimits.avoidHighImpact && exercise.isHighImpact { return false }
            return true
        }
    }

    private static func experienceRank(_ experience: Experience) -> Int {
        switch experience {
        case .beginner: 0
        case .returning: 1
        case .experienced: 2
        }
    }
}
