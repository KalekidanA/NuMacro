// NuMacroKit/Sources/NuMacroKit/Training/Exercise.swift — one exercise in the bundled catalog.
import Foundation

public struct Exercise: Codable, Sendable, Equatable, Identifiable {
    /// Kebab-case and permanent: saved workouts and swaps refer to it.
    public let id: String
    public let name: String
    public let pattern: MovementPattern
    public let primary: MuscleGroup
    public let secondary: [MuscleGroup]
    public let loadType: LoadType
    /// Every setting where it can be done.
    public let equipment: [Equipment]
    public let minExperience: Experience
    public let isCompound: Bool
    /// A big barbell or spine-loaded lift.
    public let isHeavy: Bool
    public let isHighImpact: Bool
    /// Reps are seconds.
    public let isTimed: Bool
    public let avoidFor: [Injury]
    /// Beginner start load / body weight. 0 for bodyweight and band.
    public let startLoadFactor: Double
    /// 1 is the best default, 3 the least common.
    public let priority: Int
    public let cue: String

    public init(
        id: String,
        name: String,
        pattern: MovementPattern,
        primary: MuscleGroup,
        secondary: [MuscleGroup] = [],
        loadType: LoadType,
        equipment: [Equipment],
        minExperience: Experience = .beginner,
        isCompound: Bool,
        isHeavy: Bool = false,
        isHighImpact: Bool = false,
        isTimed: Bool = false,
        avoidFor: [Injury] = [],
        startLoadFactor: Double = 0,
        priority: Int = 1,
        cue: String
    ) {
        self.id = id
        self.name = name
        self.pattern = pattern
        self.primary = primary
        self.secondary = secondary
        self.loadType = loadType
        self.equipment = equipment
        self.minExperience = minExperience
        self.isCompound = isCompound
        self.isHeavy = isHeavy
        self.isHighImpact = isHighImpact
        self.isTimed = isTimed
        self.avoidFor = avoidFor
        self.startLoadFactor = startLoadFactor
        self.priority = priority
        self.cue = cue
    }
}
