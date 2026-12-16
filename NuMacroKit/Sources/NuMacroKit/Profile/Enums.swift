// NuMacroKit/Sources/NuMacroKit/Profile/Enums.swift — the choices a user makes about themselves.
import Foundation

public enum Sex: String, Codable, Sendable, CaseIterable {
    case male, female
}

/// Activity outside the gym. Training is counted separately (see Energy/TDEE).
public enum Lifestyle: String, Codable, Sendable, CaseIterable {
    case sedentary, light, moderate, active
}

public enum Experience: String, Codable, Sendable, CaseIterable {
    case beginner, returning, experienced
}

/// The main goal. A dated event (wedding, vacation) is `UserProfile.eventDate` on top of one of these.
public enum Goal: String, Codable, Sendable, CaseIterable {
    case loseFat, buildMuscle, recomp, maintain, strength

    /// +1 gain, -1 loss, 0 hold steady.
    public var direction: Int {
        switch self {
        case .loseFat: return -1
        case .buildMuscle, .strength: return 1
        case .recomp, .maintain: return 0
        }
    }
}

public enum Pace: String, Codable, Sendable, CaseIterable {
    case slower, standard, faster
}

public enum Equipment: String, Codable, Sendable, CaseIterable {
    case fullGym, homeDumbbells, bodyweight
}

public enum Injury: String, Codable, Sendable, CaseIterable {
    case shoulder, elbow, wrist, neck, lowerBack, hip, knee, ankle
}

public enum DietTag: String, Codable, Sendable, CaseIterable {
    case vegetarian, vegan, pescatarian, halal, kosher, dairyFree, glutenFree
}

public enum Allergen: String, Codable, Sendable, CaseIterable {
    case peanut, treeNut, dairy, egg, soy, gluten, fish, shellfish, sesame
}

public enum UnitSystem: String, Codable, Sendable, CaseIterable {
    case metric, imperial
}

/// Where a body-fat value came from. Only a body scan is trusted for the BMR formula.
public enum BodyFatSource: String, Codable, Sendable, CaseIterable {
    case selfEstimate, smartScale, bodyScan
}

public enum WeightSource: String, Codable, Sendable, CaseIterable {
    case manual, healthKit
}
