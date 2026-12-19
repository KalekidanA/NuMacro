// Tests/FakeHealth.swift — a scripted stand-in for Apple Health.
import Foundation
@testable import NuMacro

actor FakeHealth: HealthProviding {
    struct Denied: Error {}

    nonisolated let isAvailable: Bool
    private var queue: [HealthWeightChanges] = []
    private let allowsWriting: Bool
    private let weightWriteAllowed: Bool
    private(set) var receivedAnchors: [Data?] = []
    private(set) var isObserving = false
    private(set) var workoutPermissionChecks = 0
    private(set) var savedWorkouts: [HealthWorkout] = []
    private var failingWorkoutSaves = 0
    private var onChange: (@Sendable () async -> Void)?

    init(isAvailable: Bool = true, allowsWriting: Bool = true, weightWriteAuthorized: Bool = true) {
        self.isAvailable = isAvailable
        self.allowsWriting = allowsWriting
        self.weightWriteAllowed = weightWriteAuthorized
    }

    func enqueue(_ changes: HealthWeightChanges) { queue.append(changes) }

    /// What HealthKit does when a scale adds a weigh-in.
    func fireObserver() async { await onChange?() }

    func requestAuthorization() async throws {}
    func weightWriteAuthorized() async -> Bool { weightWriteAllowed }
    func snapshot() async -> HealthSnapshot { HealthSnapshot() }
    func dailyActivity(days: Int, today: Date, calendar: Calendar) async throws -> [DailyActivity] { [] }

    func weightChanges(since anchor: Data?) async throws -> HealthWeightChanges {
        receivedAnchors.append(anchor)
        return queue.isEmpty ? HealthWeightChanges(added: [], deletedUUIDs: [], anchor: anchor) : queue.removeFirst()
    }

    func saveWeight(kg: Double, date: Date) async throws -> HealthWeight {
        guard allowsWriting else { throw Denied() }
        return HealthWeight(uuid: "own-1", date: date, kg: kg, isFromThisApp: true)
    }

    func canSaveWorkouts() async throws -> Bool {
        workoutPermissionChecks += 1
        return allowsWriting
    }

    func saveWorkout(_ workout: HealthWorkout) async throws -> String {
        if failingWorkoutSaves > 0 {
            failingWorkoutSaves -= 1
            throw Denied()
        }
        savedWorkouts.append(workout)
        return "workout-\(savedWorkouts.count)"
    }

    func failNextWorkoutSave() { failingWorkoutSaves += 1 }

    func startObservingWeight(onChange: @escaping @Sendable () async -> Void) async {
        isObserving = true
        self.onChange = onChange
    }

    func stopObservingWeight() async {
        isObserving = false
        onChange = nil
    }
}
