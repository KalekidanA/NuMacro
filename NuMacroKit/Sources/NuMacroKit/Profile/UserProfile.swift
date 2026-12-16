// NuMacroKit/Sources/NuMacroKit/Profile/UserProfile.swift — everything the coach knows about the user, as plain values.
import Foundation

/// Hard limits the user enters from their doctor. They always win over calculated targets.
public struct DoctorLimits: Codable, Sendable, Equatable {
    public var maxCalories: Int?
    public var minCalories: Int?
    public var sodiumLimitMg: Int?
    public var maxSessionMinutes: Int?
    public var avoidHighImpact: Bool
    public var avoidHeavyLifting: Bool
    public var notes: String

    public init(
        maxCalories: Int? = nil,
        minCalories: Int? = nil,
        sodiumLimitMg: Int? = nil,
        maxSessionMinutes: Int? = nil,
        avoidHighImpact: Bool = false,
        avoidHeavyLifting: Bool = false,
        notes: String = ""
    ) {
        self.maxCalories = maxCalories
        self.minCalories = minCalories
        self.sodiumLimitMg = sodiumLimitMg
        self.maxSessionMinutes = maxSessionMinutes
        self.avoidHighImpact = avoidHighImpact
        self.avoidHeavyLifting = avoidHeavyLifting
        self.notes = notes
    }

    public static let none = DoctorLimits()
}

public struct UserProfile: Codable, Sendable, Equatable {
    public var name: String
    public var sex: Sex
    public var birthDate: Date
    public var heightCm: Double
    /// Weight at the start of the plan. Current weight comes from the weigh-in log.
    public var startWeightKg: Double
    public var bodyFatPercent: Double?
    public var lifestyle: Lifestyle
    public var experience: Experience
    public var goal: Goal
    public var pace: Pace
    public var targetWeightKg: Double?
    public var eventDate: Date?
    public var trainingDaysPerWeek: Int
    public var sessionMinutes: Int
    public var equipment: Equipment
    public var injuries: Set<Injury>
    public var doctorLimits: DoctorLimits
    public var dietTags: Set<DietTag>
    public var allergens: Set<Allergen>
    public var likedFoods: [String]
    /// nil means use the default for the goal (see Energy/Macros).
    public var proteinPerKg: Double?
    public var unitSystem: UnitSystem
    public var startDate: Date

    public init(
        name: String = "",
        sex: Sex,
        birthDate: Date,
        heightCm: Double,
        startWeightKg: Double,
        bodyFatPercent: Double? = nil,
        lifestyle: Lifestyle = .light,
        experience: Experience = .beginner,
        goal: Goal = .buildMuscle,
        pace: Pace = .standard,
        targetWeightKg: Double? = nil,
        eventDate: Date? = nil,
        trainingDaysPerWeek: Int = 4,
        sessionMinutes: Int = 60,
        equipment: Equipment = .fullGym,
        injuries: Set<Injury> = [],
        doctorLimits: DoctorLimits = .none,
        dietTags: Set<DietTag> = [],
        allergens: Set<Allergen> = [],
        likedFoods: [String] = [],
        proteinPerKg: Double? = nil,
        unitSystem: UnitSystem = .imperial,
        startDate: Date
    ) {
        self.name = name
        self.sex = sex
        self.birthDate = birthDate
        self.heightCm = heightCm
        self.startWeightKg = startWeightKg
        self.bodyFatPercent = bodyFatPercent
        self.lifestyle = lifestyle
        self.experience = experience
        self.goal = goal
        self.pace = pace
        self.targetWeightKg = targetWeightKg
        self.eventDate = eventDate
        self.trainingDaysPerWeek = trainingDaysPerWeek
        self.sessionMinutes = sessionMinutes
        self.equipment = equipment
        self.injuries = injuries
        self.doctorLimits = doctorLimits
        self.dietTags = dietTags
        self.allergens = allergens
        self.likedFoods = likedFoods
        self.proteinPerKg = proteinPerKg
        self.unitSystem = unitSystem
        self.startDate = startDate
    }

    /// Planned training time per week, used for training energy.
    public var trainingHoursPerWeek: Double {
        Double(trainingDaysPerWeek * sessionMinutes) / 60.0
    }
}
