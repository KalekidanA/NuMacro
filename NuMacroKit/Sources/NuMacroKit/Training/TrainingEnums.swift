// NuMacroKit/Sources/NuMacroKit/Training/TrainingEnums.swift — muscles, movement patterns and load types.
import Foundation

public enum MuscleGroup: String, Codable, Sendable, CaseIterable {
    case chest, back, shoulders, biceps, triceps, quads, hamstrings, glutes, calves, core
}

/// The kind of movement a program slot asks for. The case order is the catalog order.
public enum MovementPattern: String, Codable, Sendable, CaseIterable {
    case squat, hinge, lunge
    case horizontalPush, inclinePush, verticalPush
    case horizontalPull, verticalPull
    case hipThrust, kneeExtension, kneeFlexion
    case chestFly, lateralRaise, rearDelt
    case elbowFlexion, elbowExtension
    case calfRaise, coreBrace, coreFlexion

    /// When no exercise of this pattern is allowed, take one whose primary muscle is the first of these that has any.
    public var fallbackMuscles: [MuscleGroup] {
        switch self {
        case .squat, .lunge, .kneeExtension: [.quads]
        case .hinge, .kneeFlexion: [.hamstrings, .glutes]
        case .horizontalPush, .inclinePush, .verticalPush: [.chest, .shoulders]
        case .horizontalPull, .verticalPull: [.back]
        case .hipThrust: [.glutes]
        case .chestFly: [.chest]
        case .lateralRaise, .rearDelt: [.shoulders]
        case .elbowFlexion: [.biceps]
        case .elbowExtension: [.triceps]
        case .calfRaise: [.calves]
        case .coreBrace, .coreFlexion: [.core]
        }
    }
}

public enum LoadType: String, Codable, Sendable, CaseIterable {
    case barbell, dumbbell, machine, cable, band, bodyweight

    /// Smallest load change in kg. 0 means there is no load to track, only reps.
    /// A dumbbell load is the weight of one dumbbell.
    public var stepKg: Double {
        switch self {
        case .barbell, .cable: 2.5
        case .dumbbell: 2
        case .machine: 5
        case .band, .bodyweight: 0
        }
    }
}
