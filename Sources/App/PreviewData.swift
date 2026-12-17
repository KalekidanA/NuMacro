// Sources/App/PreviewData.swift — an in-memory app model with no Apple Health access, for previews.
import Foundation
import NuMacroKit

@MainActor
enum PreviewData {
    static func model() -> AppModel? {
        guard let container = try? AppSchema.makeContainer(inMemory: true) else { return nil }
        return try? AppModel(
            container: container,
            health: PreviewHealth(),
            defaults: UserDefaults(suiteName: "preview") ?? .standard
        )
    }
}

struct PreviewHealth: HealthProviding {
    var isAvailable: Bool { true }
    func requestAuthorization() async throws {}
    func snapshot() async -> HealthSnapshot { HealthSnapshot() }
    func dailyActivity(days: Int, today: Date, calendar: Calendar) async throws -> [DailyActivity] { [] }
    func weightChanges(since anchor: Data?) async throws -> HealthWeightChanges {
        let sample = HealthWeight(uuid: "preview", date: .now, kg: 80, isFromThisApp: false)
        return HealthWeightChanges(added: [sample], deletedUUIDs: [])
    }
    func saveWeight(kg: Double, date: Date) async throws -> HealthWeight {
        HealthWeight(uuid: UUID().uuidString, date: date, kg: kg, isFromThisApp: true)
    }
    func canSaveWorkouts() async throws -> Bool { true }
    func saveWorkout(_ workout: HealthWorkout) async throws -> String { workout.id.uuidString }
    func startObservingWeight(onChange: @escaping @Sendable () async -> Void) async {}
    func stopObservingWeight() async {}
}
