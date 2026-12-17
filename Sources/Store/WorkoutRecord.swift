// Sources/Store/WorkoutRecord.swift — one saved workout, finished or still running.
import Foundation
import NuMacroKit
import SwiftData

/// A workout as plain values. It keeps its own copy of the plan, so later program changes don't rewrite it.
struct Workout: Equatable, Sendable, Identifiable {
    struct Payload: Codable, Equatable, Sendable {
        var kind: DayKind
        /// Decided at the start, so targets don't change halfway through.
        var isDeload: Bool
        var planned: [PlannedExercise]
        /// Only exercises with at least one logged set, in the order they were started.
        var logged: [LoggedExercise] = []
    }

    let id: UUID
    let startedAt: Date
    /// nil while the workout is running.
    var finishedAt: Date?
    /// Position in `Program.days`, from 0.
    let dayIndex: Int
    var payload: Payload

    var kind: DayKind { payload.kind }
    var isDeload: Bool { payload.isDeload }
    var planned: [PlannedExercise] { payload.planned }
    var logged: [LoggedExercise] { payload.logged }

    func log(for exerciseID: String) -> LoggedExercise? {
        logged.first { $0.exerciseID == exerciseID }
    }
}

@Model
final class WorkoutRecord {
    @Attribute(.unique) private(set) var id: UUID
    private(set) var startedAt: Date
    private(set) var finishedAt: Date?
    private(set) var dayIndex: Int
    /// `Workout.Payload`, encoded.
    private(set) var payload: Data
    /// The matching Apple Health workout, when there is one.
    var healthKitUUID: String?

    init(_ workout: Workout) throws {
        self.id = workout.id
        self.startedAt = workout.startedAt
        self.finishedAt = workout.finishedAt
        self.dayIndex = workout.dayIndex
        self.payload = try JSONEncoder().encode(workout.payload)
    }

    var workout: Workout {
        get throws {
            Workout(
                id: id,
                startedAt: startedAt,
                finishedAt: finishedAt,
                dayIndex: dayIndex,
                payload: try JSONDecoder().decode(Workout.Payload.self, from: payload)
            )
        }
    }

    func update(_ workout: Workout) throws {
        payload = try JSONEncoder().encode(workout.payload)
        finishedAt = workout.finishedAt
    }
}
