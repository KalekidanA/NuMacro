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
    /// nil means unknown, which is treated as not trusted.
    public var bodyFatSource: BodyFatSource?
    public var lifestyle: Lifestyle
    public var experience: Experience
    public var goal: Goal
    public var pace: Pace
    public var targetWeightKg: Double?
    /// The goal weight the user reached and chose to keep going past, so it isn't announced again.
    public var keptGoingPastKg: Double?
    public var eventDate: Date?
    /// Optional label for the event, for example "Sam's wedding".
    public var eventName: String?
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
        bodyFatSource: BodyFatSource? = nil,
        lifestyle: Lifestyle = .light,
        experience: Experience = .beginner,
        goal: Goal = .buildMuscle,
        pace: Pace = .standard,
        targetWeightKg: Double? = nil,
        keptGoingPastKg: Double? = nil,
        eventDate: Date? = nil,
        eventName: String? = nil,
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
        self.bodyFatSource = bodyFatSource
        self.lifestyle = lifestyle
        self.experience = experience
        self.goal = goal
        self.pace = pace
        self.targetWeightKg = targetWeightKg
        self.keptGoingPastKg = keptGoingPastKg
        self.eventDate = eventDate
        self.eventName = eventName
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

    /// Planned training time per week, used for training energy. A doctor's session limit wins.
    public var trainingHoursPerWeek: Double {
        let minutes = min(sessionMinutes, doctorLimits.maxSessionMinutes ?? sessionMinutes)
        return Double(trainingDaysPerWeek * minutes) / 60.0
    }
}

// Saved data from older versions may lack newer fields, so they fall back to the init defaults.
// New fields must be added here with `decodeIfPresent`.
extension DoctorLimits {
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            maxCalories: try c.decodeIfPresent(Int.self, forKey: .maxCalories),
            minCalories: try c.decodeIfPresent(Int.self, forKey: .minCalories),
            sodiumLimitMg: try c.decodeIfPresent(Int.self, forKey: .sodiumLimitMg),
            maxSessionMinutes: try c.decodeIfPresent(Int.self, forKey: .maxSessionMinutes),
            avoidHighImpact: try c.decodeIfPresent(Bool.self, forKey: .avoidHighImpact) ?? false,
            avoidHeavyLifting: try c.decodeIfPresent(Bool.self, forKey: .avoidHeavyLifting) ?? false,
            notes: try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        )
    }
}

// Saved data from older versions may lack newer fields, so they fall back to the init defaults.
// New fields must be added here with `decodeIfPresent`.
extension UserProfile {
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try c.decodeIfPresent(String.self, forKey: .name) ?? "",
            sex: try c.decode(Sex.self, forKey: .sex),
            birthDate: try c.decode(Date.self, forKey: .birthDate),
            heightCm: try c.decode(Double.self, forKey: .heightCm),
            startWeightKg: try c.decode(Double.self, forKey: .startWeightKg),
            bodyFatPercent: try c.decodeIfPresent(Double.self, forKey: .bodyFatPercent),
            bodyFatSource: try c.decodeIfPresent(BodyFatSource.self, forKey: .bodyFatSource),
            lifestyle: try c.decodeIfPresent(Lifestyle.self, forKey: .lifestyle) ?? .light,
            experience: try c.decodeIfPresent(Experience.self, forKey: .experience) ?? .beginner,
            goal: try c.decodeIfPresent(Goal.self, forKey: .goal) ?? .buildMuscle,
            pace: try c.decodeIfPresent(Pace.self, forKey: .pace) ?? .standard,
            targetWeightKg: try c.decodeIfPresent(Double.self, forKey: .targetWeightKg),
            keptGoingPastKg: try c.decodeIfPresent(Double.self, forKey: .keptGoingPastKg),
            eventDate: try c.decodeIfPresent(Date.self, forKey: .eventDate),
            eventName: try c.decodeIfPresent(String.self, forKey: .eventName),
            trainingDaysPerWeek: try c.decodeIfPresent(Int.self, forKey: .trainingDaysPerWeek) ?? 4,
            sessionMinutes: try c.decodeIfPresent(Int.self, forKey: .sessionMinutes) ?? 60,
            equipment: try c.decodeIfPresent(Equipment.self, forKey: .equipment) ?? .fullGym,
            injuries: try c.decodeIfPresent(Set<Injury>.self, forKey: .injuries) ?? [],
            doctorLimits: try c.decodeIfPresent(DoctorLimits.self, forKey: .doctorLimits) ?? .none,
            dietTags: try c.decodeIfPresent(Set<DietTag>.self, forKey: .dietTags) ?? [],
            allergens: try c.decodeIfPresent(Set<Allergen>.self, forKey: .allergens) ?? [],
            likedFoods: try c.decodeIfPresent([String].self, forKey: .likedFoods) ?? [],
            proteinPerKg: try c.decodeIfPresent(Double.self, forKey: .proteinPerKg),
            unitSystem: try c.decodeIfPresent(UnitSystem.self, forKey: .unitSystem) ?? .imperial,
            startDate: try c.decode(Date.self, forKey: .startDate)
        )
    }
}
