// NuMacroKit/Sources/NuMacroKit/Training/Program.swift — a planned program, and what the user logs against it.
import Foundation

public struct Prescription: Codable, Sendable, Equatable {
    public let sets: Int
    /// Seconds when the exercise is timed, like `maxReps`.
    public let minReps: Int
    public let maxReps: Int
    /// Reps in reserve. Nil for timed exercises.
    public let targetRIR: Int?
    public let restSeconds: Int

    public init(sets: Int, minReps: Int, maxReps: Int, targetRIR: Int?, restSeconds: Int) {
        self.sets = sets
        self.minReps = minReps
        self.maxReps = maxReps
        self.targetRIR = targetRIR
        self.restSeconds = restSeconds
    }
}

public struct PlannedExercise: Codable, Sendable, Equatable {
    public let exerciseID: String
    public let prescription: Prescription

    public init(exerciseID: String, prescription: Prescription) {
        self.exerciseID = exerciseID
        self.prescription = prescription
    }
}

public struct ProgramDay: Codable, Sendable, Equatable {
    /// Position in `Program.days`, from 0.
    public let index: Int
    public let kind: DayKind
    public let exercises: [PlannedExercise]

    public init(index: Int, kind: DayKind, exercises: [PlannedExercise]) {
        self.index = index
        self.kind = kind
        self.exercises = exercises
    }
}

public struct Program: Codable, Sendable, Equatable {
    public let split: Split
    public let days: [ProgramDay]

    public init(split: Split, days: [ProgramDay]) {
        self.split = split
        self.days = days
    }
}

/// What to do next for one exercise.
public struct SetTarget: Codable, Sendable, Equatable {
    /// Nil means there is no load to track.
    public let loadKg: Double?
    public let reps: Int
    public let sets: Int

    public init(loadKg: Double?, reps: Int, sets: Int) {
        self.loadKg = loadKg
        self.reps = reps
        self.sets = sets
    }
}

public struct LoggedSet: Codable, Sendable, Equatable {
    public var loadKg: Double?
    public var reps: Int

    public init(loadKg: Double?, reps: Int) {
        self.loadKg = loadKg
        self.reps = reps
    }
}

/// One exercise in one workout. It keeps the rep range it was planned with, so later plan changes don't rewrite history.
public struct LoggedExercise: Codable, Sendable, Equatable {
    public var exerciseID: String
    public var date: Date
    public var minReps: Int
    public var maxReps: Int
    public var sets: [LoggedSet]
    /// Reps in reserve after the last set. Nil when the user skipped the question.
    public var rir: Int?
    public var isDeload: Bool

    public init(
        exerciseID: String,
        date: Date,
        minReps: Int,
        maxReps: Int,
        sets: [LoggedSet] = [],
        rir: Int? = nil,
        isDeload: Bool = false
    ) {
        self.exerciseID = exerciseID
        self.date = date
        self.minReps = minReps
        self.maxReps = maxReps
        self.sets = sets
        self.rir = rir
        self.isDeload = isDeload
    }
}

public struct PersonalRecord: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case estimatedMax, reps
    }

    public let exerciseID: String
    public let kind: Kind
    public let value: Double
    public let previous: Double

    public init(exerciseID: String, kind: Kind, value: Double, previous: Double) {
        self.exerciseID = exerciseID
        self.kind = kind
        self.value = value
        self.previous = previous
    }
}
