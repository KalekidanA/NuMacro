// Sources/Health/HealthProviding.swift — plain values read from Apple Health, and the interface the app uses.
import Foundation
import NuMacroKit

/// One body-weight sample in Apple Health.
struct HealthWeight: Sendable, Equatable {
    let uuid: String
    let date: Date
    let kg: Double
    /// True when NuMacro wrote this sample itself.
    let isFromThisApp: Bool
}

/// What changed in Apple Health since the last read.
struct HealthWeightChanges: Sendable, Equatable {
    var added: [HealthWeight]
    var deletedUUIDs: [String]
    /// Pass back on the next read to only get newer changes.
    var anchor: Data?
}

/// Body data used to pre-fill onboarding. Anything missing or not shared is nil.
struct HealthSnapshot: Sendable, Equatable {
    var sex: Sex?
    var birthDate: Date?
    var heightCm: Double?
    var weightKg: Double?
    /// 0 to 100.
    var bodyFatPercent: Double?
}

struct DailyActivity: Sendable, Equatable {
    let day: Date
    let steps: Double
    let activeKcal: Double
}

/// A finished workout to save in Apple Health.
struct HealthWorkout: Sendable, Equatable {
    /// The app's own id. Saving the same workout twice never makes a copy.
    let id: UUID
    let start: Date
    let end: Date
}

protocol HealthProviding: Sendable {
    var isAvailable: Bool { get }
    /// Shows Apple's permission sheet the first time. Returns normally even if the user declines,
    /// because Apple never tells apps which reads were declined.
    func requestAuthorization() async throws
    /// True when NuMacro is allowed to save weight to Apple Health. HealthKit exposes write status,
    /// unlike read status, so a denial here tells us the user turned the connection off.
    func weightWriteAuthorized() async -> Bool
    func snapshot() async -> HealthSnapshot
    /// One entry per day that has data, oldest first, for the last `days` days including today.
    func dailyActivity(days: Int, today: Date, calendar: Calendar) async throws -> [DailyActivity]
    func weightChanges(since anchor: Data?) async throws -> HealthWeightChanges
    func saveWeight(kg: Double, date: Date) async throws -> HealthWeight
    /// True when workouts can be saved. Shows Apple's permission sheet only if the user was never asked.
    func canSaveWorkouts() async throws -> Bool
    /// Saves a strength workout and returns its Apple Health id.
    func saveWorkout(_ workout: HealthWorkout) async throws -> String
    /// Calls `onChange` whenever weights change in Apple Health, also while the app is in the background.
    func startObservingWeight(onChange: @escaping @Sendable () async -> Void) async
    func stopObservingWeight() async
}
