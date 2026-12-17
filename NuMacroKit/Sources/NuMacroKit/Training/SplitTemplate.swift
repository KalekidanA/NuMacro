// NuMacroKit/Sources/NuMacroKit/Training/SplitTemplate.swift — which split fits the week, and the slots of each day.
import Foundation

public enum Split: String, Codable, Sendable, CaseIterable {
    case fullBody, upperLower, pushPullLegs, pushPullLegsUpperLower, fullBodyUpperLower
}

public enum DayKind: String, Codable, Sendable, CaseIterable {
    case fullBodyA, fullBodyB, fullBodyC
    case upperA, upperB, lowerA, lowerB
    case push, pull, legs

    /// Slots in priority order. Short sessions drop slots from the end.
    public var slots: [MovementPattern] {
        switch self {
        case .fullBodyA:
            [.squat, .horizontalPush, .horizontalPull, .hinge, .lateralRaise, .coreBrace, .elbowFlexion, .calfRaise]
        case .fullBodyB:
            [.hinge, .verticalPush, .verticalPull, .lunge, .chestFly, .coreFlexion, .elbowExtension, .rearDelt]
        case .fullBodyC:
            [.lunge, .inclinePush, .horizontalPull, .hipThrust, .lateralRaise, .coreBrace, .elbowFlexion, .elbowExtension]
        case .upperA:
            [.horizontalPush, .horizontalPull, .verticalPush, .verticalPull, .elbowFlexion, .elbowExtension, .lateralRaise, .rearDelt]
        case .upperB:
            [.verticalPull, .inclinePush, .horizontalPull, .lateralRaise, .elbowExtension, .elbowFlexion, .chestFly, .rearDelt]
        case .lowerA:
            [.squat, .hinge, .lunge, .kneeFlexion, .calfRaise, .coreBrace, .kneeExtension, .hipThrust]
        case .lowerB:
            [.hinge, .squat, .hipThrust, .kneeExtension, .calfRaise, .coreFlexion, .kneeFlexion, .lunge]
        case .push:
            [.horizontalPush, .verticalPush, .inclinePush, .lateralRaise, .elbowExtension, .chestFly, .coreBrace, .lateralRaise]
        case .pull:
            [.verticalPull, .horizontalPull, .rearDelt, .elbowFlexion, .horizontalPull, .elbowFlexion, .coreFlexion, .verticalPull]
        case .legs:
            [.squat, .hinge, .lunge, .kneeFlexion, .calfRaise, .kneeExtension, .hipThrust, .coreBrace]
        }
    }
}

/// A split and its days in order, before any exercises are chosen.
public struct SplitTemplate: Codable, Sendable, Equatable {
    public let split: Split
    public let days: [DayKind]

    public init(split: Split, days: [DayKind]) {
        self.split = split
        self.days = days
    }

    /// Under 1 day counts as 1, and more than 6 days still gives 6 workouts.
    public static func choose(goal: Goal, experience: Experience, days: Int) -> SplitTemplate {
        switch days {
        case ...1:
            return SplitTemplate(split: .fullBody, days: [.fullBodyA])
        case 2:
            return SplitTemplate(split: .fullBody, days: [.fullBodyA, .fullBodyB])
        case 3:
            if experience == .experienced, goal == .buildMuscle {
                return SplitTemplate(split: .pushPullLegs, days: [.push, .pull, .legs])
            }
            return SplitTemplate(split: .fullBody, days: [.fullBodyA, .fullBodyB, .fullBodyC])
        case 4:
            return SplitTemplate(split: .upperLower, days: [.upperA, .lowerA, .upperB, .lowerB])
        case 5:
            if experience == .beginner {
                return SplitTemplate(split: .fullBodyUpperLower, days: [.fullBodyA, .upperA, .lowerA, .upperB, .lowerB])
            }
            return SplitTemplate(split: .pushPullLegsUpperLower, days: [.push, .pull, .legs, .upperA, .lowerA])
        default:
            return SplitTemplate(split: .pushPullLegs, days: [.push, .pull, .legs, .push, .pull, .legs])
        }
    }
}
